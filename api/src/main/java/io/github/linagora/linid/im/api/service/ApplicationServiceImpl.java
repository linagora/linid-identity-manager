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

package io.github.linagora.linid.im.api.service;

import io.github.linagora.linid.im.api.model.application.ApplicationMapper;
import io.github.linagora.linid.im.api.model.application.ApplicationRecord;
import io.github.linagora.linid.im.api.model.application.OidcScope;
import io.github.linagora.linid.im.api.model.user.UserPrincipal;
import io.github.linagora.linid.im.api.persistence.interceptor.RlsInterceptor;
import io.github.linagora.linid.im.api.persistence.model.Application;
import io.github.linagora.linid.im.api.persistence.model.ApplicationView;
import io.github.linagora.linid.im.api.persistence.model.ApplicationViewQueryFilterDto;
import io.github.linagora.linid.im.api.persistence.repository.ApplicationRepository;
import io.github.linagora.linid.im.api.persistence.repository.ApplicationRuleRepository;
import io.github.linagora.linid.im.api.persistence.repository.ApplicationViewRepository;
import io.github.linagora.linid.im.api.service.validation.ApplicationScopesValidator;
import io.github.linagora.linid.im.api.service.validation.SystemApplicationValidator;
import io.github.linagora.linid.im.corelib.exception.ApiException;
import io.github.linagora.linid.im.corelib.i18n.I18nMessage;
import io.github.zorin95670.specification.SpringQueryFilterSpecification;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.apache.commons.lang3.StringUtils;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import static io.github.linagora.linid.im.api.service.DataIntegrityViolations.UNIQUE_VIOLATION;
import static io.github.linagora.linid.im.api.service.DataIntegrityViolations.hasSqlState;

/**
 * Default implementation of {@link ApplicationService}.
 *
 * <p>Provides CRUD operations for applications, enforcing the uniqueness of the application code.
 * The {@code claimsTemplateChecksum} is computed from the {@code scopes} and the {@code claimsTemplate}, so that
 * a change of either recomputes the claims of the application. The scopes are stored in the standard order, so that
 * the same scopes given in another order keep the checksum. The {@code script}, its
 * {@code scriptChecksum}, the {@code deployedAt} date and the {@code configuration} are managed by a separate
 * process and are never set from the API requests.</p>
 */
@Service
@RequiredArgsConstructor
@Transactional
public class ApplicationServiceImpl implements ApplicationService {

    /**
     * Scopes held by every application, and the only ones of an application created without scopes.
     */
    static final List<String> DEFAULT_SCOPES = List.of(OidcScope.OPENID.value());

    /**
     * Claims template of an application without specific claims.
     */
    static final String EMPTY_CLAIMS_TEMPLATE = "{}";

    /**
     * Separator between the scopes and the claims template in the input of the claims checksum.
     */
    static final String CHECKSUM_SEPARATOR = "\n---\n";

    /**
     * Repository used to manage {@link Application} persistence operations.
     */
    private final ApplicationRepository applicationRepository;

    /**
     * Repository used to manage {@link ApplicationView} persistence operations.
     */
    private final ApplicationViewRepository applicationViewRepository;

    /**
     * Mapper used to convert application entities and DTOs.
     */
    private final ApplicationMapper mapper;

    /**
     * Repository used to load the active rules of an application.
     */
    private final ApplicationRuleRepository applicationRuleRepository;

    /**
     * Service generating the OPA policy script from the active rules.
     */
    private final OpaService opaService;

    /**
     * Service computing the claims template and script checksums.
     */
    private final ChecksumService checksumService;

    /**
     * Validator protecting the system-reserved application from any mutation.
     */
    private final SystemApplicationValidator systemApplicationValidator;

    /**
     * Validator of the scopes of the applications.
     */
    private final ApplicationScopesValidator applicationScopesValidator;

    /**
     * Interceptor setting the RLS context of the calling user for the current transaction.
     */
    private final RlsInterceptor rlsInterceptor;

    @Override
    public Application create(final UserPrincipal userPrincipal, final ApplicationRecord application) {
        rlsInterceptor.securize(userPrincipal);

        if (applicationRepository.findByCode(application.code()).isPresent()) {
            throw codeAlreadyExists(application.code());
        }

        var scopes = scopes(application.scopes(), DEFAULT_SCOPES);
        var claimsTemplate = StringUtils.defaultIfBlank(application.claimsTemplate(), EMPTY_CLAIMS_TEMPLATE);

        var entity = mapper.toEntity(application, userPrincipal);
        entity.setScopes(scopes);
        entity.setClaimsTemplate(claimsTemplate);
        entity.setClaimsTemplateChecksum(claimsChecksum(scopes, claimsTemplate));

        // The check above only finds the applications that the caller can read, while the unique constraint covers
        // all of them; a concurrent request can also take the code after the check.
        try {
            return applicationRepository.saveAndFlush(entity);
        } catch (DataIntegrityViolationException e) {
            if (hasSqlState(e, UNIQUE_VIOLATION)) {
                throw codeAlreadyExists(application.code());
            }

            throw e;
        }
    }

    @Override
    @Transactional(readOnly = true)
    public Page<ApplicationView> findAll(final UserPrincipal userPrincipal,
                                         final ApplicationViewQueryFilterDto filters,
                                         final Pageable pageable) {
        rlsInterceptor.securize(userPrincipal);

        var specification = new SpringQueryFilterSpecification<>(ApplicationView.class, filters);

        return applicationViewRepository.findAll(specification, pageable);
    }

    @Override
    @Transactional(readOnly = true)
    public Application findById(final UserPrincipal userPrincipal, final UUID id) {
        rlsInterceptor.securize(userPrincipal);

        return applicationRepository.findById(id)
            .orElseThrow(() -> new ApiException(
                HttpStatus.NOT_FOUND.value(),
                I18nMessage.of("error.application.not_found", Map.of("id", id.toString()))
            ));
    }

    @Override
    @Transactional(readOnly = true)
    public void existsById(final UserPrincipal userPrincipal, final UUID id) {
        rlsInterceptor.securize(userPrincipal);

        if (applicationRepository.existsById(id)) {
            return;
        }

        throw new ApiException(HttpStatus.NOT_FOUND.value(),
            I18nMessage.of("error.application.not_found", Map.of("id", id.toString())));
    }

    @Override
    public void ensureChangeable(final UserPrincipal userPrincipal, final UUID id) {
        rlsInterceptor.securize(userPrincipal);

        existsById(userPrincipal, id);

        if (applicationRepository.findForUpdateById(id).isEmpty()) {
            throw new ApiException(HttpStatus.FORBIDDEN.value(), I18nMessage.of("error.access.denied"));
        }
    }

    @Override
    @Transactional(readOnly = true)
    public ApplicationView findViewById(final UserPrincipal userPrincipal, final UUID id) {
        rlsInterceptor.securize(userPrincipal);

        return applicationViewRepository.findById(id)
            .orElseThrow(() -> new ApiException(
                HttpStatus.NOT_FOUND.value(),
                I18nMessage.of("error.application.not_found", Map.of("id", id.toString()))
            ));
    }

    @Override
    public Application update(final UserPrincipal userPrincipal, final UUID id,
                              final ApplicationRecord application) {
        rlsInterceptor.securize(userPrincipal);

        var entity = findById(userPrincipal, id);

        systemApplicationValidator.ensureApplicationIsMutable(entity);

        var specifications = new SpringQueryFilterSpecification<>(Application.class, Map.of(
            "id", List.of("not_" + id.toString()),
            "code", List.of(application.code())
        ));

        if (!applicationRepository.findAll(specifications).isEmpty()) {
            throw codeAlreadyExists(application.code());
        }

        var scopes = scopes(application.scopes(), entity.getScopes());
        var claimsTemplate = entity.getClaimsTemplate();
        if (application.claimsTemplate() != null) {
            claimsTemplate = StringUtils.defaultIfBlank(application.claimsTemplate(), EMPTY_CLAIMS_TEMPLATE);
        }

        var claimsTemplateChecksum = claimsChecksum(scopes, claimsTemplate);

        if (!claimsTemplateChecksum.equals(entity.getClaimsTemplateChecksum())) {
            entity.setClaimsTemplateChecksum(claimsTemplateChecksum);
        }

        entity.setCode(application.code());
        entity.setName(application.name());
        entity.setDomain(application.domain());
        entity.setDescription(application.description());
        entity.setType(application.type());
        entity.setScopes(scopes);
        entity.setClaimsTemplate(claimsTemplate);

        if (application.extraParameters() != null) {
            entity.setExtraParameters(application.extraParameters());
        }

        entity.setUpdatedBy(userPrincipal.getId());

        // The check above only finds the applications that the caller can read, while the unique constraint covers
        // all of them; a concurrent request can also take the code after the check.
        try {
            return applicationRepository.saveAndFlush(entity);
        } catch (DataIntegrityViolationException e) {
            if (hasSqlState(e, UNIQUE_VIOLATION)) {
                throw codeAlreadyExists(application.code());
            }

            throw e;
        }
    }

    /**
     * Builds the error of a code already used by another application.
     *
     * @param code the code already used
     * @return the API exception with HTTP 400 status
     */
    private ApiException codeAlreadyExists(final String code) {
        return new ApiException(
            HttpStatus.BAD_REQUEST.value(),
            I18nMessage.of("error.application.code.already_exists", Map.of("code", code))
        );
    }

    @Override
    public void deleteById(final UserPrincipal userPrincipal, final UUID id) {
        rlsInterceptor.securize(userPrincipal);

        var entity = findById(userPrincipal, id);

        systemApplicationValidator.ensureApplicationIsMutable(entity);

        applicationRepository.delete(entity);
    }

    @Override
    public void regeneratePolicy(final UserPrincipal userPrincipal, final UUID applicationId) {
        rlsInterceptor.securize(userPrincipal);

        var application = applicationRepository.findById(applicationId)
            .orElseThrow(() -> new ApiException(
                HttpStatus.NOT_FOUND.value(),
                I18nMessage.of("error.application.not_found", Map.of("id", applicationId.toString()))
            ));

        var activeRules = applicationRuleRepository
            .findByApplicationIdAndDisabledFalseOrderByPriorityAsc(applicationId);

        var script = opaService.generate(application, activeRules);
        var checksum = checksumService.compute(script);

        if (checksum.equals(application.getScriptChecksum())) {
            // The generated script is unchanged: skip the update to avoid resetting the deployment status.
            return;
        }

        // TODO: replace once updatePolicy (raw script string) is reworked — workaround for stale @Version +
        //  @Generated updateDate after a prior operation in the same session
        // An update that matches no row is forbidden by the policies when the application is still there; otherwise a
        // concurrent request deleted it after the lookup above.
        if (applicationRepository.updatePolicy(applicationId, script, checksum) == 0) {
            if (applicationRepository.existsById(applicationId)) {
                throw new ApiException(HttpStatus.FORBIDDEN.value(), I18nMessage.of("error.access.denied"));
            }

            throw new ApiException(
                HttpStatus.NOT_FOUND.value(),
                I18nMessage.of("error.application.not_found", Map.of("id", applicationId.toString()))
            );
        }
    }

    /**
     * Validates the requested scopes, adds {@code openid} when they omit it and puts them in the standard order, or
     * gives the default scopes when none is requested.
     *
     * @param requestedScopes the scopes of the request, {@code null} when it has none
     * @param defaultScopes   the scopes kept when the request has none
     * @return the scopes to store, in the standard order
     * @throws ApiException when the requested scopes are invalid
     */
    private List<String> scopes(final List<String> requestedScopes, final List<String> defaultScopes) {
        if (requestedScopes == null) {
            return defaultScopes;
        }
        applicationScopesValidator.validate(requestedScopes);
        var scopes = new HashSet<>(requestedScopes);
        scopes.addAll(DEFAULT_SCOPES);
        return OidcScope.inStandardOrder(scopes);
    }

    /**
     * Computes the checksum of the claims of an application: the scopes joined by a newline, the
     * {@link #CHECKSUM_SEPARATOR}, then the claims template. The scopes, without newline, cannot hold the separator,
     * so that two different pairs of scopes and template never give the same input.
     *
     * @param scopes         the scopes of the application
     * @param claimsTemplate the specific claims template of the application
     * @return the SHA-256 checksum, in lowercase hexadecimal
     */
    private String claimsChecksum(final List<String> scopes, final String claimsTemplate) {
        return checksumService.compute(String.join("\n", scopes) + CHECKSUM_SEPARATOR + claimsTemplate);
    }
}
