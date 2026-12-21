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

import io.github.linagora.linid.im.sync.config.SyncDataProperties;
import io.github.linagora.linid.im.sync.model.oidc.ClaimType;
import io.github.linagora.linid.im.sync.model.oidc.OidcScope;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.stream.Collectors;
import org.springframework.stereotype.Service;
import tools.jackson.databind.DeserializationFeature;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectReader;
import tools.jackson.databind.json.JsonMapper;
import tools.jackson.databind.node.ObjectNode;

/**
 * Implementation of {@link ScopeClaimsService}.
 *
 * <p>The templates are checked when the service is created, so that a wrong configuration stops the startup:
 * every standard scope has a template, no other scope is configured, and each template, rendered with an empty
 * payload, is a JSON object holding only claims of its scope, of their type. The required {@code sub} is only
 * checked when rendering the claims of an account, the empty payload having none.</p>
 */
@Service
public class ScopeClaimsServiceImpl implements ScopeClaimsService {

    /**
     * Prefix of the messages of the startup check, naming the configuration property.
     */
    private static final String CONFIGURATION = "sync-data.job.scopes";

    /**
     * Name of the required claim of the scope {@code openid}.
     */
    private static final String SUB = "sub";

    /**
     * Maximum length of the {@code sub} claim (OpenID Connect Core 1.0, 2).
     */
    private static final int SUB_MAX_LENGTH = 255;

    /**
     * Templates of the claims of the scopes, by scope name.
     */
    private final Map<String, String> templates;

    /**
     * Service rendering the templates.
     */
    private final JinjaService jinjaService;

    /**
     * Reader parsing the rendered claims, keeping their decimal numbers exactly as written, like the specific claims.
     */
    private final ObjectReader claimsReader;

    /**
     * Creates the service and checks the templates of the scopes.
     *
     * @param properties   the {@code sync-data.job} configuration, holding the templates of the scopes
     * @param jinjaService the service rendering the templates
     * @param jsonMapper   the mapper parsing the rendered claims
     * @throws IllegalStateException when a standard scope has no template, when a configured scope is not standard,
     *                               or when a template, rendered with an empty payload, breaks the rules of the claims
     *                               of its scope
     */
    public ScopeClaimsServiceImpl(final SyncDataProperties properties, final JinjaService jinjaService,
                                  final JsonMapper jsonMapper) {
        this.templates = Map.copyOf(properties.scopes());
        this.jinjaService = jinjaService;
        this.claimsReader = jsonMapper.reader().with(DeserializationFeature.USE_BIG_DECIMAL_FOR_FLOATS);
        checkTemplates();
    }

    @Override
    public ObjectNode render(final String scope, final Map<String, Object> context) {
        OidcScope oidcScope = OidcScope.fromValue(scope)
            .orElseThrow(() -> new IllegalArgumentException("Unknown scope '" + scope + "'"));
        ObjectNode claims = check(oidcScope, context);

        if (oidcScope == OidcScope.OPENID) {
            checkSub(claims);
        }
        return claims;
    }

    @Override
    public void checkSub(final ObjectNode claims) {
        JsonNode sub = claims.get(SUB);
        if (sub == null) {
            throw new IllegalArgumentException("The scope 'openid' gives no 'sub' claim, which is required");
        }
        if (!sub.isString() || sub.stringValue().length() > SUB_MAX_LENGTH
            || !StandardCharsets.US_ASCII.newEncoder().canEncode(sub.stringValue())) {
            throw new IllegalArgumentException("The 'sub' claim is not a string, is longer than " + SUB_MAX_LENGTH
                + " characters or holds a character that is not ASCII");
        }
    }

    /**
     * Checks the configured scopes and renders each template with an empty payload.
     *
     * @throws IllegalStateException when the configuration breaks one of the rules of the class
     */
    private void checkTemplates() {
        for (String scope : templates.keySet()) {
            if (OidcScope.fromValue(scope).isEmpty()) {
                throw new IllegalStateException(CONFIGURATION + " names the scope '" + scope
                    + "', which is not a standard scope: " + standardScopes());
            }
        }

        Map<String, Object> emptyContext = Map.of("payload", Map.of(), "allow", false, "roles", List.of());
        for (OidcScope scope : OidcScope.values()) {
            if (!templates.containsKey(scope.value())) {
                throw new IllegalStateException(CONFIGURATION + " has no template for the standard scope '"
                    + scope.value() + "'");
            }
            try {
                check(scope, emptyContext);
            } catch (IllegalArgumentException e) {
                throw new IllegalStateException(CONFIGURATION + ": " + e.getMessage(), e);
            }
        }
    }

    /**
     * Renders the template of a scope, then checks and cleans its claims.
     *
     * <p>The names are checked first, so that a claim outside the scope is refused even when it is rendered as
     * {@code null}; then the claims rendered as {@code null} or as an empty string are left out, and the type of each
     * other claim is checked.</p>
     *
     * @param scope   the scope
     * @param context the variables of the template
     * @return the claims of the scope
     * @throws IllegalArgumentException when the rendered claims break the rules of the scope
     */
    private ObjectNode check(final OidcScope scope, final Map<String, Object> context) {
        JsonNode rendered;
        try {
            rendered = claimsReader.readTree(jinjaService.render(templates.get(scope.value()), context));
        } catch (RuntimeException e) {
            // Without its cause, whose message it holds: the pairError alert logs the message of the root cause, which
            // must name the scope
            throw new IllegalArgumentException("The template of the scope '" + scope.value()
                + "' cannot be rendered as JSON: " + e.getMessage());
        }
        if (!(rendered instanceof ObjectNode claims)) {
            throw new IllegalArgumentException("The template of the scope '" + scope.value()
                + "' is not rendered as a JSON object");
        }

        for (String name : new ArrayList<>(claims.propertyNames())) {
            ClaimType type = scope.claims().get(name);
            if (type == null) {
                throw new IllegalArgumentException("The scope '" + scope.value() + "' gives the claim '" + name
                    + "', which is not one of its claims: " + String.join(", ", scope.claims().keySet()));
            }
            JsonNode value = claims.get(name);
            if (type == ClaimType.ADDRESS) {
                checkAddressMembers(scope, name, value);
            }
            if (isAbsent(value) || type == ClaimType.ADDRESS && value.isObject() && value.isEmpty()) {
                claims.remove(name);
            } else if (!type.matches(value)) {
                throw new IllegalArgumentException("The claim '" + name + "' of the scope '" + scope.value()
                    + "' is not of type " + type.name().toLowerCase(Locale.ROOT));
            }
        }
        return claims;
    }

    /**
     * Checks the members of an {@code address} claim, and leaves out those rendered as {@code null} or as an empty
     * string. An address left without member is then absent.
     *
     * @param scope   the scope of the claim
     * @param name    the name of the claim
     * @param address the value of the claim
     * @throws IllegalArgumentException when a member is not a member of the address, or is not a string
     */
    private static void checkAddressMembers(final OidcScope scope, final String name, final JsonNode address) {
        if (!(address instanceof ObjectNode members)) {
            return;
        }
        for (String member : new ArrayList<>(members.propertyNames())) {
            if (!ClaimType.ADDRESS_MEMBERS.contains(member)) {
                throw new IllegalArgumentException("The member '" + member + "' of the claim '" + name
                    + "' of the scope '" + scope.value() + "' is not one of its members: "
                    + String.join(", ", ClaimType.ADDRESS_MEMBERS.stream().sorted().toList()));
            }
            if (isAbsent(members.get(member))) {
                members.remove(member);
            } else if (!members.get(member).isString()) {
                throw new IllegalArgumentException("The member '" + member + "' of the claim '" + name
                    + "' of the scope '" + scope.value() + "' is not a string");
            }
        }
    }

    /**
     * Tells whether a claim or a member is absent: rendered as {@code null} or as an empty string (OpenID Connect Core
     * 1.0, 5.1).
     *
     * @param value the rendered value
     * @return {@code true} when the value is to be left out
     */
    private static boolean isAbsent(final JsonNode value) {
        return value.isNull() || value.isString() && value.stringValue().isEmpty();
    }

    /**
     * Lists the standard scopes, for the messages.
     *
     * @return the names of the standard scopes, separated by commas
     */
    private static String standardScopes() {
        return Arrays.stream(OidcScope.values()).map(OidcScope::value).collect(Collectors.joining(", "));
    }
}
