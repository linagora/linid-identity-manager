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

import io.github.linagora.linid.im.api.model.manager.ManagerRecord;
import io.github.linagora.linid.im.api.model.user.UserPrincipal;
import io.github.linagora.linid.im.api.persistence.interceptor.RlsInterceptor;
import io.github.linagora.linid.im.api.persistence.model.ManagedResourceTypeEnum;
import io.github.linagora.linid.im.api.persistence.model.Manager;
import io.github.linagora.linid.im.api.persistence.model.ManagerView;
import io.github.linagora.linid.im.api.persistence.model.ManagerViewQueryFilterDto;
import io.github.linagora.linid.im.api.persistence.repository.ManagerRepository;
import io.github.linagora.linid.im.api.persistence.repository.ManagerViewRepository;
import io.github.linagora.linid.im.corelib.exception.ApiException;
import io.github.linagora.linid.im.corelib.i18n.I18nMessage;
import io.github.zorin95670.specification.SpringQueryFilterSpecification;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.function.BiConsumer;
import lombok.RequiredArgsConstructor;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.domain.Specification;
import org.springframework.http.HttpStatus;
import org.springframework.orm.ObjectOptimisticLockingFailureException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import static io.github.linagora.linid.im.api.service.DataIntegrityViolations.FOREIGN_KEY_VIOLATION;
import static io.github.linagora.linid.im.api.service.DataIntegrityViolations.UNIQUE_VIOLATION;
import static io.github.linagora.linid.im.api.service.DataIntegrityViolations.hasSqlState;
import static io.github.linagora.linid.im.api.service.DataIntegrityViolations.violatedConstraint;

/**
 * Default implementation of {@link ManagerService}.
 *
 * <p>Stores the managers of the organizational units, groups and applications in the {@code managers} table,
 * where the identifier of the managed resource goes to the column of its type. Checks the existence of the
 * resource with the service of its domain, and maps the rejections of the database (unique and foreign key
 * violations) to the errors of the resource type.</p>
 */
@Service
@RequiredArgsConstructor
@Transactional
public class ManagerServiceImpl implements ManagerService {

    /**
     * Name of the foreign key of the {@code managers} table on the manager account. The foreign keys of the table
     * are unnamed: PostgreSQL names them {@code managers_<column>_fkey}.
     */
    private static final String ACCOUNT_FOREIGN_KEY = "managers_act_id_fkey";

    /**
     * Repository used to manage {@link Manager} persistence operations.
     */
    private final ManagerRepository managerRepository;

    /**
     * Read-only repository for {@link ManagerView}.
     */
    private final ManagerViewRepository managerViewRepository;

    /**
     * Service used to check the existence of the managed organizational units.
     */
    private final OrganizationalUnitService organizationalUnitService;

    /**
     * Service used to check the existence of the managed groups.
     */
    private final GroupService groupService;

    /**
     * Service used to check the existence of the managed applications.
     */
    private final ApplicationService applicationService;

    /**
     * Service used to check the existence of the manager accounts.
     */
    private final AccountService accountService;

    /**
     * Interceptor setting the RLS context of the calling user for the current transaction.
     */
    private final RlsInterceptor rlsInterceptor;

    @Override
    @Transactional(readOnly = true)
    public Page<ManagerView> findAll(final UserPrincipal userPrincipal,
                                     final ManagedResourceTypeEnum resourceType,
                                     final UUID resourceId,
                                     final ManagerViewQueryFilterDto filters,
                                     final Pageable pageable) {
        rlsInterceptor.securize(userPrincipal);

        resourceExists(userPrincipal, resourceType, resourceId);

        filters.setResourceId(List.of(resourceId.toString()));

        Specification<ManagerView> specification = new SpringQueryFilterSpecification<>(ManagerView.class, filters)
            .and((root, query, builder) -> builder.equal(root.get("resourceType"), resourceType));

        return managerViewRepository.findAll(specification, pageable);
    }

    @Override
    public Manager add(final UserPrincipal userPrincipal,
                       final ManagedResourceTypeEnum resourceType,
                       final UUID resourceId,
                       final ManagerRecord record) {
        rlsInterceptor.securize(userPrincipal);

        resourceExists(userPrincipal, resourceType, resourceId);
        accountService.existsById(userPrincipal, record.accountId());

        var errors = errorsOf(resourceType);

        if (managerRepository.existsByResourceTypeAndResourceIdAndAccountId(resourceType, resourceId,
            record.accountId())) {
            throw managerAlreadyExists(errors, record.accountId());
        }

        var entity = switch (resourceType) {
            case ORGANIZATIONAL_UNIT -> Manager.builder().organizationalUnitId(resourceId);
            case GROUP -> Manager.builder().groupId(resourceId);
            case APPLICATION -> Manager.builder().applicationId(resourceId);
        };

        entity.accountId(record.accountId())
            .createdBy(userPrincipal.getId())
            .updatedBy(userPrincipal.getId());

        // Flush so that a rejection by the database surfaces here rather than at commit time: the same manager
        // added, or the resource or the account deleted, by a concurrent request after the checks above.
        try {
            return managerRepository.saveAndFlush(entity.build());
        } catch (DataIntegrityViolationException e) {
            if (hasSqlState(e, UNIQUE_VIOLATION)) {
                throw managerAlreadyExists(errors, record.accountId());
            }

            if (hasSqlState(e, FOREIGN_KEY_VIOLATION)) {
                throw referenceNotFound(e, errors, resourceId, record.accountId());
            }

            throw e;
        }
    }

    @Override
    public void remove(final UserPrincipal userPrincipal,
                       final ManagedResourceTypeEnum resourceType,
                       final UUID resourceId,
                       final UUID accountId) {
        rlsInterceptor.securize(userPrincipal);

        resourceExists(userPrincipal, resourceType, resourceId);

        var errors = errorsOf(resourceType);
        var manager = managerRepository.findByResourceTypeAndResourceIdAndAccountId(resourceType, resourceId, accountId)
            .orElseThrow(() -> managerNotFound(errors, accountId));

        // Flush so that a removal by a concurrent request after the lookup above surfaces here rather than at commit
        // time: the delete then matches no row, which Hibernate reports as an optimistic lock failure.
        try {
            managerRepository.delete(manager);
            managerRepository.flush();
        } catch (ObjectOptimisticLockingFailureException e) {
            throw managerNotFound(errors, accountId);
        }
    }

    /**
     * Checks that the managed resource exists, with the service of its domain.
     *
     * @param userPrincipal the authenticated user performing the operation
     * @param resourceType  the type of the managed resource
     * @param resourceId    the identifier of the organizational unit, group or application
     */
    private void resourceExists(final UserPrincipal userPrincipal,
                                final ManagedResourceTypeEnum resourceType,
                                final UUID resourceId) {
        BiConsumer<UserPrincipal, UUID> existsById = switch (resourceType) {
            case ORGANIZATIONAL_UNIT -> organizationalUnitService::existsById;
            case GROUP -> groupService::existsById;
            case APPLICATION -> applicationService::existsById;
        };

        existsById.accept(userPrincipal, resourceId);
    }

    /**
     * Gives the errors of a type of managed resource.
     *
     * @param resourceType the type of the managed resource
     * @return the message keys and the foreign key name of the type
     */
    private static ResourceErrors errorsOf(final ManagedResourceTypeEnum resourceType) {
        return switch (resourceType) {
            case ORGANIZATIONAL_UNIT -> new ResourceErrors(
                "error.organizational.unit.not_found",
                "error.organizational.unit.manager.already_exists",
                "error.organizational.unit.manager.not_found",
                "managers_oun_id_fkey");
            case GROUP -> new ResourceErrors(
                "error.group.not_found",
                "error.group.manager.already_exists",
                "error.group.manager.not_found",
                "managers_grp_id_fkey");
            case APPLICATION -> new ResourceErrors(
                "error.application.not_found",
                "error.application_manager.already_exists",
                "error.application_manager.not_found",
                "managers_app_id_fkey");
        };
    }

    /**
     * Builds the 400 {@link ApiException} raised when an account is already a manager of the resource.
     *
     * @param errors    the errors of the type of the managed resource
     * @param accountId the identifier of the account already manager
     * @return the exception to throw
     */
    private static ApiException managerAlreadyExists(final ResourceErrors errors, final UUID accountId) {
        return new ApiException(
            HttpStatus.BAD_REQUEST.value(),
            I18nMessage.of(errors.managerAlreadyExists(), Map.of("id", accountId.toString()))
        );
    }

    /**
     * Builds the 404 {@link ApiException} raised when an account is not a manager of the resource.
     *
     * @param errors    the errors of the type of the managed resource
     * @param accountId the identifier of the account that is not a manager
     * @return the exception to throw
     */
    private static ApiException managerNotFound(final ResourceErrors errors, final UUID accountId) {
        return new ApiException(
            HttpStatus.NOT_FOUND.value(),
            I18nMessage.of(errors.managerNotFound(), Map.of("id", accountId.toString()))
        );
    }

    /**
     * Builds the 404 {@link ApiException} of the resource or the account whose foreign key the database rejected.
     *
     * @param exception  the foreign key violation raised by the flush
     * @param errors     the errors of the type of the managed resource
     * @param resourceId the identifier of the managed resource
     * @param accountId  the identifier of the manager account
     * @return the 404 exception of the missing reference, or {@code exception} when its constraint is not known
     */
    private static RuntimeException referenceNotFound(final DataIntegrityViolationException exception,
                                                      final ResourceErrors errors,
                                                      final UUID resourceId,
                                                      final UUID accountId) {
        var constraint = violatedConstraint(exception);

        if (errors.foreignKey().equals(constraint)) {
            return new ApiException(
                HttpStatus.NOT_FOUND.value(),
                I18nMessage.of(errors.resourceNotFound(), Map.of("id", resourceId.toString()))
            );
        }

        if (ACCOUNT_FOREIGN_KEY.equals(constraint)) {
            return new ApiException(
                HttpStatus.NOT_FOUND.value(),
                I18nMessage.of("error.account.not_found", Map.of("id", accountId.toString()))
            );
        }

        return exception;
    }

    /**
     * Errors of a type of managed resource.
     *
     * @param resourceNotFound     message key of the missing resource
     * @param managerAlreadyExists message key of an account already manager of the resource
     * @param managerNotFound      message key of an account that is not a manager of the resource
     * @param foreignKey           name of the foreign key of the {@code managers} table on the resource
     */
    private record ResourceErrors(String resourceNotFound,
                                  String managerAlreadyExists,
                                  String managerNotFound,
                                  String foreignKey) {
    }
}
