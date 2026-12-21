/*
 * Copyright (C) 2020-2026 Linagora
 *
 * This program is free software: you can redistribute it and/or modify it under the terms of the GNU Affero General
 * Public License as published by the Free Software Foundation, either version 3 of the License, or (at your option)
 * any later version, provided you comply with the Additional Terms applicable for LinID Identity Manager software by
 * LINAGORA pursuant to Section 7 of the GNU Affero General Public License, subsections (b), (c), and (e), pursuant to
 * which these Appropriate Legal Notices must notably (i) retain the display of the "LinID™" trademark/logo at the top
 * of the interface window, the display of the “You are using the Open Source and free version of LinID™, powered by
 * Linagora © 2009–2013. Contribute to LinID R&D by subscribing to an Enterprise offer!” infobox and in the e-mails
 * sent with the Program, notice appended to any type of outbound messages (e.g. e-mail and meeting requests) as well
 * as in the LinID Identity Manager user interface, (ii) retain all hypertext links between LinID Identity Manager
 * and https://linid.org/, as well as between LINAGORA and LINAGORA.com, and (iii) refrain from infringing LINAGORA
 * intellectual property rights over its trademarks and commercial brands. Other Additional Terms apply, see
 * <http://www.linagora.com/licenses/> for more details.
 *
 * This program is distributed in the hope that it will be useful, but WITHOUT ANY WARRANTY; without even the implied
 * warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the GNU Affero General Public License for more
 * details.
 *
 * You should have received a copy of the GNU Affero General Public License and its applicable Additional Terms for
 * LinID Identity Manager along with this program. If not, see <http://www.gnu.org/licenses/> for the GNU Affero
 * General Public License version 3 and <http://www.linagora.com/licenses/> for the Additional Terms applicable to the
 * LinID Identity Manager software.
 */

package io.github.linagora.linid.im.sync.service;

import io.github.linagora.linid.im.sync.exception.OpaUnreachableException;
import io.github.linagora.linid.im.sync.exception.RightsComputationException;
import io.github.linagora.linid.im.sync.model.opa.OpaResult;
import io.github.linagora.linid.im.sync.model.rights.ComputedRightRecord;
import io.github.linagora.linid.im.sync.persistence.model.AccountComputedRightView;
import java.util.List;
import java.util.Map;
import java.util.Set;
import org.springframework.stereotype.Service;
import tools.jackson.databind.DeserializationFeature;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectReader;
import tools.jackson.databind.json.JsonMapper;
import tools.jackson.databind.node.ObjectNode;

/**
 * Default implementation of {@link RightsComputationService}: evaluates the policy with {@link OpaService}, renders the
 * claims of the scopes of the application with {@link ScopeClaimsService}, and its specific claims template with
 * {@link JinjaService}.
 *
 * <p>The templates are rendered with the variables {@code payload}, the payload of the account, {@code allow} and
 * {@code roles}, returned by OPA. The specific claims template is not validated when linid-api saves it: the rendered
 * text must be a JSON object, otherwise the pair is in error.</p>
 */
@Service
public class RightsComputationServiceImpl implements RightsComputationService {

    /**
     * Service evaluating the policies of the applications.
     */
    private final OpaService opaService;

    /**
     * Service rendering the specific claims templates.
     */
    private final JinjaService jinjaService;

    /**
     * Service rendering and checking the claims of the standard OpenID Connect scopes.
     */
    private final ScopeClaimsService scopeClaimsService;

    /**
     * Mapper writing the merged claims.
     */
    private final JsonMapper jsonMapper;

    /**
     * Reader parsing the rendered specific claims, keeping their decimal numbers exactly as written.
     */
    private final ObjectReader claimsReader;

    /**
     * Creates the service computing the rights of the pairs.
     *
     * @param opaService         the service evaluating the policies of the applications
     * @param jinjaService       the service rendering the specific claims templates
     * @param scopeClaimsService the service rendering the claims of the scopes
     * @param jsonMapper         the mapper parsing and writing the claims
     */
    public RightsComputationServiceImpl(final OpaService opaService, final JinjaService jinjaService,
                                        final ScopeClaimsService scopeClaimsService, final JsonMapper jsonMapper) {
        this.opaService = opaService;
        this.jinjaService = jinjaService;
        this.scopeClaimsService = scopeClaimsService;
        this.jsonMapper = jsonMapper;
        this.claimsReader = jsonMapper.reader().with(DeserializationFeature.USE_BIG_DECIMAL_FOR_FLOATS);
    }

    @Override
    public ComputedRightRecord compute(final AccountComputedRightView pair, final Set<String> roleNames) {
        try {
            OpaResult result = opaService.evaluate(pair.getApplicationCode(), pair.getPayload());
            String claims = claims(pair, result);
            alertUnknownRoles(pair, result.roles(), roleNames);
            return new ComputedRightRecord(result.allow(), result.roles(), claims);
        } catch (OpaUnreachableException e) {
            // Concerns every pair: OpaService already logged the opaUnreachable alert, and the step fails
            throw e;
        } catch (RuntimeException e) {
            throw new RightsComputationException("Unable to compute the rights of the pair " + context(pair), e);
        }
    }

    /**
     * Renders the claims of the pair with the payload of the account and the OPA result.
     *
     * <p>The claims of each scope are added in the order of the scopes, then the specific claims, which override the
     * claims of the scopes with the same name. A specific claim without value is left out, and overrides nothing. The
     * {@code sub} is checked again on the merged claims, since a specific claim can override it.</p>
     *
     * @param pair   the pair, with the payload of the account, the scopes and the claims template of the application
     * @param result the OPA result of the pair
     * @return the claims, as a JSON object
     * @throws IllegalArgumentException when the claims of a scope are refused, when the specific claims template is
     *                                  rendered as valid JSON that is not an object, such as {@code null}, or when it
     *                                  overrides the {@code sub} of the scopes with an invalid one
     */
    private String claims(final AccountComputedRightView pair, final OpaResult result) {
        Map<String, Object> context = Map.of(
            "payload", pair.getPayload(),
            "allow", result.allow(),
            "roles", result.roles());
        ObjectNode claims = jsonMapper.createObjectNode();
        for (String scope : pair.getScopes()) {
            claims.setAll(scopeClaimsService.render(scope, context));
        }
        claims.setAll(specificClaims(jinjaService.render(pair.getClaimsTemplate(), context)));
        scopeClaimsService.checkSub(claims);
        return jsonMapper.writeValueAsString(claims);
    }

    /**
     * Parses the rendered specific claims template, checks that it is a JSON object, and leaves out its claims rendered
     * as {@code null} or as an empty string, like those of the scopes. The members of the objects are kept as rendered.
     *
     * @param claims the rendered specific claims template
     * @return the specific claims that have a value
     * @throws IllegalArgumentException when the rendered text is valid JSON but not an object, such as {@code null}
     */
    private ObjectNode specificClaims(final String claims) {
        JsonNode node = claimsReader.readTree(claims);
        if (!(node instanceof ObjectNode object)) {
            throw new IllegalArgumentException("The claims template is not rendered as a JSON object");
        }
        object.removeIf(value -> value.isNull() || value.isString() && value.stringValue().isEmpty());
        return object;
    }

    /**
     * Logs the {@code unknownRole} alert when OPA returned roles missing from the roles of the application.
     *
     * @param pair      the pair
     * @param roles     the roles returned by OPA
     * @param roleNames the names of the roles of the application
     */
    private static void alertUnknownRoles(final AccountComputedRightView pair, final List<String> roles,
                                          final Set<String> roleNames) {
        List<String> unknownRoles = roles.stream().filter(role -> !roleNames.contains(role)).toList();
        if (!unknownRoles.isEmpty()) {
            AlertService.unknownRole(context(pair) + ", roles=" + unknownRoles, null);
        }
    }

    /**
     * Identifies a pair in the alerts.
     *
     * @param pair the pair
     * @return the external identifier of the account and the code of the application
     */
    private static String context(final AccountComputedRightView pair) {
        return "account=" + pair.getExternalId() + ", application=" + pair.getApplicationCode();
    }
}
