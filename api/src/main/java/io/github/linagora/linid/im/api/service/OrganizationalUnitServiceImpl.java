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

import io.github.linagora.linid.im.api.model.common.CommonMapper;
import io.github.linagora.linid.im.api.model.common.PeriodRecord;
import io.github.linagora.linid.im.api.model.organizationalunit.OrganizationalUnitAccountRecord;
import io.github.linagora.linid.im.api.model.organizationalunit.OrganizationalUnitAccountUpdateRecord;
import io.github.linagora.linid.im.api.model.organizationalunit.OrganizationalUnitManagerRecord;
import io.github.linagora.linid.im.api.model.organizationalunit.OrganizationalUnitMapper;
import io.github.linagora.linid.im.api.model.organizationalunit.OrganizationalUnitReactivationRecord;
import io.github.linagora.linid.im.api.model.organizationalunit.OrganizationalUnitRecord;
import io.github.linagora.linid.im.api.model.organizationalunit.OrganizationalUnitRelationMapper;
import io.github.linagora.linid.im.api.model.organizationalunit.OrganizationalUnitStatusMapper;
import io.github.linagora.linid.im.api.model.organizationalunit.OrganizationalUnitSuspensionRecord;
import io.github.linagora.linid.im.api.model.user.UserPrincipal;
import io.github.linagora.linid.im.api.persistence.interceptor.RlsInterceptor;
import io.github.linagora.linid.im.api.persistence.model.OrganizationalUnit;
import io.github.linagora.linid.im.api.persistence.model.OrganizationalUnitAccount;
import io.github.linagora.linid.im.api.persistence.model.OrganizationalUnitAccountView;
import io.github.linagora.linid.im.api.persistence.model.OrganizationalUnitAccountViewQueryFilterDto;
import io.github.linagora.linid.im.api.persistence.model.OrganizationalUnitDistinctView;
import io.github.linagora.linid.im.api.persistence.model.OrganizationalUnitManager;
import io.github.linagora.linid.im.api.persistence.model.OrganizationalUnitManagerView;
import io.github.linagora.linid.im.api.persistence.model.OrganizationalUnitManagerViewQueryFilterDto;
import io.github.linagora.linid.im.api.persistence.model.OrganizationalUnitStatus;
import io.github.linagora.linid.im.api.persistence.model.OrganizationalUnitView;
import io.github.linagora.linid.im.api.persistence.model.OrganizationalUnitViewQueryFilterDto;
import io.github.linagora.linid.im.api.persistence.repository.OrganizationalUnitAccountRepository;
import io.github.linagora.linid.im.api.persistence.repository.OrganizationalUnitAccountViewRepository;
import io.github.linagora.linid.im.api.persistence.repository.OrganizationalUnitManagerRepository;
import io.github.linagora.linid.im.api.persistence.repository.OrganizationalUnitManagerViewRepository;
import io.github.linagora.linid.im.api.persistence.repository.OrganizationalUnitRelationRepository;
import io.github.linagora.linid.im.api.persistence.repository.OrganizationalUnitRepository;
import io.github.linagora.linid.im.api.persistence.repository.OrganizationalUnitStatusRepository;
import io.github.linagora.linid.im.api.persistence.repository.OrganizationalUnitDistinctViewRepository;
import io.github.linagora.linid.im.api.persistence.repository.RoleRepository;
import io.github.linagora.linid.im.api.service.validation.OrganizationalUnitReactivationValidator;
import io.github.linagora.linid.im.api.service.validation.OrganizationalUnitSuspensionValidator;
import io.github.linagora.linid.im.corelib.exception.ApiException;
import io.github.linagora.linid.im.corelib.i18n.I18nMessage;
import io.github.zorin95670.executor.SpringQueryExecutor;
import io.github.zorin95670.specification.SpringQueryFilterSpecification;
import jakarta.annotation.PostConstruct;
import lombok.Getter;
import lombok.RequiredArgsConstructor;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

import java.time.OffsetDateTime;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.UUID;

import static io.github.linagora.linid.im.api.service.DataIntegrityViolations.FOREIGN_KEY_VIOLATION;
import static io.github.linagora.linid.im.api.service.DataIntegrityViolations.UNIQUE_VIOLATION;
import static io.github.linagora.linid.im.api.service.DataIntegrityViolations.hasSqlState;
import static io.github.linagora.linid.im.api.service.DataIntegrityViolations.violatedConstraint;

/**
 * Default implementation of {@link OrganizationalUnitService}.
 *
 * <p>Provides access and management operations for organizational units and
 * their hierarchical relations.
 * <p>The root organizational unit is loaded once at startup.</p>
 */
@Service
@RequiredArgsConstructor
@Transactional
public class OrganizationalUnitServiceImpl implements OrganizationalUnitService {

    /**
     * Repository used to manage {@link OrganizationalUnit} persistence operations.
     */
    private final OrganizationalUnitRepository organizationalUnitRepository;

    /**
     * Repository used to manage {@link OrganizationalUnitView} persistence operations.
     */
    private final OrganizationalUnitDistinctViewRepository organizationalUnitDistinctViewRepository;

    /**
     * Repository used to manage {@link OrganizationalUnitAccountView} persistence operations.
     */
    private final OrganizationalUnitAccountViewRepository organizationalUnitAccountViewRepository;

    /**
     * Repository used to manage {@link OrganizationalUnitAccount} relationship persistence operations.
     */
    private final OrganizationalUnitAccountRepository organizationalUnitAccountRepository;

    /**
     * Repository used to manage {@link OrganizationalUnitManager} persistence operations.
     */
    private final OrganizationalUnitManagerRepository organizationalUnitManagerRepository;

    /**
     * Repository used to read {@link OrganizationalUnitManagerView} projections.
     */
    private final OrganizationalUnitManagerViewRepository organizationalUnitManagerViewRepository;

    /**
     * Service used to check the existence of accounts to attach or to add as managers.
     */
    private final AccountService accountService;

    /**
     * Repository used to check the existence of the functional role held by an attached account.
     */
    private final RoleRepository roleRepository;

    /**
     * Repository used to manage organizational unit relation persistence operations.
     */
    private final OrganizationalUnitRelationRepository organizationalUnitRelationRepository;

    /**
     * Mapper used to convert organizational unit entities and DTOs.
     */
    private final OrganizationalUnitMapper mapper;

    /**
     * Mapper used to convert organizational unit relation entities and DTOs.
     */
    private final OrganizationalUnitRelationMapper relationMapper;

    /**
     * Repository used to manage {@link OrganizationalUnitStatus} persistence operations.
     */
    private final OrganizationalUnitStatusRepository organizationalUnitStatusRepository;

    /**
     * Mapper applying organizational unit status mutations onto the persisted entity.
     */
    private final OrganizationalUnitStatusMapper organizationalUnitStatusMapper;

    /**
     * Shared mapper converting between API period records and persistence ranges, used to compute
     * the reconstructed periods carried by the status-mutation business logic.
     */
    private final CommonMapper commonMapper;

    /**
     * Validator enforcing the business rules of the organizational unit suspension flow.
     */
    private final OrganizationalUnitSuspensionValidator organizationalUnitSuspensionValidator;

    /**
     * Validator enforcing the business rules of the organizational unit reactivation flow.
     */
    private final OrganizationalUnitReactivationValidator organizationalUnitReactivationValidator;

    /**
     * Executor used to build and execute dynamic Spring Data JPA queries.
     */
    private final SpringQueryExecutor executor;

    /**
     * Interceptor setting the RLS context of the calling user for the current transaction.
     */
    private final RlsInterceptor rlsInterceptor;

    /**
     * Transaction manager starting the transaction in which the root organizational unit is read.
     */
    private final PlatformTransactionManager transactionManager;

    /**
     * Root organizational unit, loaded once at startup by {@link #loadRoot()}.
     */
    @Getter
    private OrganizationalUnit root;

    /**
     * Loads the root organizational unit at startup.
     *
     * <p>Loading it at startup rather than on the first call means that a user's transaction never has to open a
     * second transaction, and take a second pooled connection, to read it. No user is bound to the startup, so it is
     * read in a system RLS context.</p>
     *
     * @throws ApiException if no root organizational unit exists
     */
    @PostConstruct
    public void loadRoot() {
        var transaction = new TransactionTemplate(transactionManager);
        transaction.setReadOnly(true);

        root = transaction.execute(status -> {
            rlsInterceptor.securizeAsSystem();

            return organizationalUnitRepository.findByNameAndType("root", "root")
                .orElseThrow(() -> new ApiException(
                    HttpStatus.INTERNAL_SERVER_ERROR.value(),
                    I18nMessage.of("error.organizational.unit.root.not_found")
                ));
        });
    }

    @Override
    public OrganizationalUnit create(final UserPrincipal userPrincipal,
                                     final OrganizationalUnitRecord organizationalUnit) {
        rlsInterceptor.securize(userPrincipal);

        if ("root".equalsIgnoreCase(organizationalUnit.name()) || "root".equalsIgnoreCase(organizationalUnit.type())) {
            throw new ApiException(
                HttpStatus.BAD_REQUEST.value(),
                I18nMessage.of("error.organizational.unit.root")
            );
        }

        var parent = findById(userPrincipal, organizationalUnit.parent());

        if (organizationalUnitRepository.findByNameAndType(organizationalUnit.name(), organizationalUnit.type())
            .isPresent()) {
            throw new ApiException(
                HttpStatus.BAD_REQUEST.value(),
                I18nMessage.of(
                    "error.organizational.unit.already_exists",
                    Map.of("name", organizationalUnit.name(), "type", organizationalUnit.type())
                )
            );
        }

        var entity = mapper.toEntity(organizationalUnit, userPrincipal);

        entity = organizationalUnitRepository.save(entity);

        var relation = relationMapper.toEntity(entity, parent, userPrincipal);

        organizationalUnitRelationRepository.save(relation);

        return entity;
    }

    @Override
    public void existsById(final UserPrincipal userPrincipal, final UUID id) {
        rlsInterceptor.securize(userPrincipal);

        if (organizationalUnitRepository.existsById(id)) {
            return;
        }

        throw new ApiException(
            HttpStatus.NOT_FOUND.value(),
            I18nMessage.of("error.organizational.unit.not_found", Map.of("id", id.toString()))
        );
    }

    @Override
    @Transactional(readOnly = true)
    public boolean isManagedBy(final UserPrincipal userPrincipal,
                               final UUID organizationalUnitId,
                               final UUID accountId) {
        rlsInterceptor.securize(userPrincipal);

        return organizationalUnitManagerRepository.isManagerOfOrganizationalUnitOrAncestor(
            accountId, organizationalUnitId);
    }

    @Override
    public OrganizationalUnit findById(final UserPrincipal userPrincipal, final UUID id) {
        rlsInterceptor.securize(userPrincipal);

        return organizationalUnitRepository.findById(id)
            .orElseThrow(() -> new ApiException(
                HttpStatus.NOT_FOUND.value(),
                I18nMessage.of("error.organizational.unit.not_found", Map.of("id", id.toString()))
            ));
    }

    @Override
    public OrganizationalUnitDistinctView findViewById(final UserPrincipal userPrincipal, final UUID id) {
        rlsInterceptor.securize(userPrincipal);

        return organizationalUnitDistinctViewRepository.findFirstById(id)
            .orElseThrow(() -> new ApiException(
                HttpStatus.NOT_FOUND.value(),
                I18nMessage.of("error.organizational.unit.not_found", Map.of("id", id.toString()))
            ));
    }

    @Override
    public Page<OrganizationalUnitDistinctView> findAll(final UserPrincipal userPrincipal,
                                                        final OrganizationalUnitViewQueryFilterDto filters,
                                                        final Pageable pageable) {
        rlsInterceptor.securize(userPrincipal);

        var specification = new SpringQueryFilterSpecification<>(OrganizationalUnitView.class, filters);

        return executor.findDistinctPageEntities(
            OrganizationalUnitView.class,
            OrganizationalUnitDistinctView.class,
            specification,
            pageable
        );
    }

    @Override
    public Page<OrganizationalUnitAccountView> findAllAccounts(
        final UserPrincipal userPrincipal,
        final OrganizationalUnitAccountViewQueryFilterDto filters,
        final Pageable pageable) {
        rlsInterceptor.securize(userPrincipal);

        var specification = new SpringQueryFilterSpecification<>(OrganizationalUnitAccountView.class, filters);

        return organizationalUnitAccountViewRepository.findAll(specification, pageable);
    }

    @Override
    public OrganizationalUnitAccount attachAccount(
        final UserPrincipal userPrincipal,
        final UUID organizationalUnitId,
        final OrganizationalUnitAccountRecord record) {
        rlsInterceptor.securize(userPrincipal);

        existsById(userPrincipal, organizationalUnitId);
        accountService.existsById(userPrincipal, record.accountId());
        assertRoleExists(record.roleId());

        if (organizationalUnitAccountRepository.existsByOrganizationalUnitIdAndAccountId(
            organizationalUnitId, record.accountId())) {
            throw new ApiException(
                HttpStatus.BAD_REQUEST.value(),
                I18nMessage.of("error.organizational.unit.account.already_attached",
                    Map.of("id", record.accountId().toString()))
            );
        }

        var entity = OrganizationalUnitAccount.builder()
            .organizationalUnitId(organizationalUnitId)
            .accountId(record.accountId())
            .roleId(record.roleId())
            .extraParameters(Objects.requireNonNullElseGet(record.extraParameters(), HashMap::new))
            .createdBy(userPrincipal.getId())
            .updatedBy(userPrincipal.getId())
            .build();

        return organizationalUnitAccountRepository.save(entity);
    }

    @Override
    public OrganizationalUnitAccount updateAccountRelation(
        final UserPrincipal userPrincipal,
        final UUID organizationalUnitId,
        final UUID accountId,
        final OrganizationalUnitAccountUpdateRecord record) {
        rlsInterceptor.securize(userPrincipal);

        existsById(userPrincipal, organizationalUnitId);

        var entity = findRelation(organizationalUnitId, accountId);

        if (record.roleId() != null) {
            assertRoleExists(record.roleId());
            entity.setRoleId(record.roleId());
        }

        if (record.extraParameters() != null) {
            entity.setExtraParameters(record.extraParameters());
        }

        entity.setUpdatedBy(userPrincipal.getId());

        return organizationalUnitAccountRepository.save(entity);
    }

    /**
     * Ensures a functional role exists.
     *
     * @param roleId the unique identifier of the functional role
     * @throws ApiException with a 404 status when no role matches the identifier
     */
    private void assertRoleExists(final UUID roleId) {
        if (!roleRepository.existsById(roleId)) {
            throw new ApiException(
                HttpStatus.NOT_FOUND.value(),
                I18nMessage.of("error.role.not_found", Map.of("id", roleId.toString()))
            );
        }
    }

    @Override
    public void detachAccount(final UserPrincipal userPrincipal,
                              final UUID organizationalUnitId,
                              final UUID accountId) {
        rlsInterceptor.securize(userPrincipal);

        existsById(userPrincipal, organizationalUnitId);

        organizationalUnitAccountRepository.delete(findRelation(organizationalUnitId, accountId));
    }

    @Override
    public Page<OrganizationalUnitManagerView> findAllManagers(
        final UserPrincipal userPrincipal,
        final OrganizationalUnitManagerViewQueryFilterDto filters,
        final Pageable pageable) {
        rlsInterceptor.securize(userPrincipal);

        var specification = new SpringQueryFilterSpecification<>(OrganizationalUnitManagerView.class, filters);

        return organizationalUnitManagerViewRepository.findAll(specification, pageable);
    }

    @Override
    public OrganizationalUnitManager addManager(
        final UserPrincipal userPrincipal,
        final UUID organizationalUnitId,
        final OrganizationalUnitManagerRecord record) {
        rlsInterceptor.securize(userPrincipal);

        existsById(userPrincipal, organizationalUnitId);
        accountService.existsById(userPrincipal, record.accountId());

        if (organizationalUnitManagerRepository.existsByOrganizationalUnitIdAndAccountId(
            organizationalUnitId, record.accountId())) {
            throw managerAlreadyExists(record.accountId());
        }

        var entity = OrganizationalUnitManager.builder()
            .organizationalUnitId(organizationalUnitId)
            .accountId(record.accountId())
            .createdBy(userPrincipal.getId())
            .updatedBy(userPrincipal.getId())
            .build();

        // Flush so that a rejection by the database surfaces here rather than at commit time: the same manager
        // added, or the organizational unit or the account deleted, by a concurrent request after the checks above.
        try {
            return organizationalUnitManagerRepository.saveAndFlush(entity);
        } catch (DataIntegrityViolationException e) {
            if (hasSqlState(e, UNIQUE_VIOLATION)) {
                throw managerAlreadyExists(record.accountId());
            }

            if (hasSqlState(e, FOREIGN_KEY_VIOLATION)) {
                throw managerReferenceNotFound(e, organizationalUnitId, record.accountId());
            }

            throw e;
        }
    }

    @Override
    public void removeManager(final UserPrincipal userPrincipal,
                              final UUID organizationalUnitId,
                              final UUID accountId) {
        rlsInterceptor.securize(userPrincipal);

        existsById(userPrincipal, organizationalUnitId);

        var manager = organizationalUnitManagerRepository
            .findByOrganizationalUnitIdAndAccountId(organizationalUnitId, accountId)
            .orElseThrow(() -> managerNotFound(accountId));

        organizationalUnitManagerRepository.delete(manager);
    }

    /**
     * Builds the error returned when the account is not a manager of the organizational unit.
     *
     * @param accountId the account identifier
     * @return an {@link ApiException} with HTTP 404
     */
    private ApiException managerNotFound(final UUID accountId) {
        return new ApiException(
            HttpStatus.NOT_FOUND.value(),
            I18nMessage.of("error.organizational.unit.manager.not_found", Map.of("id", accountId.toString()))
        );
    }

    /**
     * Builds the error returned when the account is already a manager of the organizational unit.
     *
     * @param accountId the account identifier
     * @return an {@link ApiException} with HTTP 400
     */
    private ApiException managerAlreadyExists(final UUID accountId) {
        return new ApiException(
            HttpStatus.BAD_REQUEST.value(),
            I18nMessage.of("error.organizational.unit.manager.already_exists", Map.of("id", accountId.toString()))
        );
    }

    /**
     * Builds the 404 {@link ApiException} of the organizational unit or the account whose foreign key the database
     * rejected. The foreign keys of {@code organizational_unit_managers} are unnamed: PostgreSQL names them
     * {@code organizational_unit_managers_<column>_fkey}.
     *
     * @param exception            the foreign key violation raised by the flush
     * @param organizationalUnitId the organizational unit identifier
     * @param accountId            the account identifier
     * @return the 404 exception of the missing reference, or {@code exception} when its constraint is not known
     */
    private RuntimeException managerReferenceNotFound(final DataIntegrityViolationException exception,
                                                      final UUID organizationalUnitId,
                                                      final UUID accountId) {
        return switch (violatedConstraint(exception)) {
            case "organizational_unit_managers_oun_id_fkey" -> new ApiException(
                HttpStatus.NOT_FOUND.value(),
                I18nMessage.of("error.organizational.unit.not_found", Map.of("id", organizationalUnitId.toString()))
            );
            case "organizational_unit_managers_act_id_fkey" -> new ApiException(
                HttpStatus.NOT_FOUND.value(),
                I18nMessage.of("error.account.not_found", Map.of("id", accountId.toString()))
            );
            case null, default -> exception;
        };
    }

    /**
     * Retrieves the relationship between an organizational unit and an account, throwing a 404
     * {@link ApiException} when the account is not attached to the organizational unit.
     *
     * @param organizationalUnitId the organizational unit identifier
     * @param accountId            the account identifier
     * @return the {@link OrganizationalUnitAccount} relationship
     */
    private OrganizationalUnitAccount findRelation(final UUID organizationalUnitId, final UUID accountId) {
        return organizationalUnitAccountRepository
            .findByOrganizationalUnitIdAndAccountId(organizationalUnitId, accountId)
            .orElseThrow(() -> new ApiException(
                HttpStatus.NOT_FOUND.value(),
                I18nMessage.of("error.organizational.unit.account.not_attached",
                    Map.of("id", accountId.toString()))
            ));
    }

    @Override
    public void deleteById(final UserPrincipal userPrincipal, final UUID id) {
        rlsInterceptor.securize(userPrincipal);

        if (getRoot().getId().equals(id)) {
            throw new ApiException(
                HttpStatus.BAD_REQUEST.value(),
                I18nMessage.of("error.organizational.unit.root.delete")
            );
        }

        existsById(userPrincipal, id);

        organizationalUnitRepository.deleteById(id);
    }

    @Override
    public OrganizationalUnit update(final UserPrincipal userPrincipal,
                                     final UUID id,
                                     final OrganizationalUnitRecord organizationalUnit) {
        rlsInterceptor.securize(userPrincipal);

        if (getRoot().getId().equals(id)) {
            throw new ApiException(
                HttpStatus.BAD_REQUEST.value(),
                I18nMessage.of("error.organizational.unit.root.update")
            );
        }

        if ("root".equalsIgnoreCase(organizationalUnit.name())
            || "root".equalsIgnoreCase(organizationalUnit.type())) {
            throw new ApiException(
                HttpStatus.BAD_REQUEST.value(),
                I18nMessage.of("error.organizational.unit.root")
            );
        }

        var specifications = new SpringQueryFilterSpecification<>(OrganizationalUnit.class, Map.of(
            "id", List.of("not_" + id.toString()),
            "name", List.of(organizationalUnit.name()),
            "type", List.of(organizationalUnit.type())
        ));

        if (!organizationalUnitRepository.findAll(specifications).isEmpty()) {
            throw alreadyExists(organizationalUnit);
        }

        var entity = findById(userPrincipal, id);

        entity.setName(organizationalUnit.name());
        entity.setType(organizationalUnit.type());

        if (organizationalUnit.extraParameters() != null) {
            entity.setExtraParameters(organizationalUnit.extraParameters());
        }

        // The check above only finds the organizational units that the caller can read, while the unique constraint
        // covers all of them; a concurrent request can also take the name and type after the check.
        try {
            return organizationalUnitRepository.saveAndFlush(entity);
        } catch (DataIntegrityViolationException e) {
            if (hasSqlState(e, UNIQUE_VIOLATION)) {
                throw alreadyExists(organizationalUnit);
            }

            throw e;
        }
    }

    /**
     * Builds the error of a name and type already used by another organizational unit.
     *
     * @param organizationalUnit the organizational unit whose name and type are already used
     * @return the API exception with HTTP 400 status
     */
    private ApiException alreadyExists(final OrganizationalUnitRecord organizationalUnit) {
        return new ApiException(
            HttpStatus.BAD_REQUEST.value(),
            I18nMessage.of(
                "error.organizational.unit.already_exists",
                Map.of("name", organizationalUnit.name(), "type", organizationalUnit.type())
            )
        );
    }

    @Override
    public OrganizationalUnitDistinctView suspend(final UserPrincipal userPrincipal,
                                                  final UUID id,
                                                  final OrganizationalUnitSuspensionRecord record) {
        rlsInterceptor.securize(userPrincipal);

        ensureOrganizationalUnitExists(id);
        OrganizationalUnitStatus status = loadStatus(id);

        organizationalUnitSuspensionValidator.validate(status, record, id);

        organizationalUnitStatusMapper.applySuspension(status, record, userPrincipal.getId());
        organizationalUnitStatusRepository.saveAndFlush(status);

        return findViewById(userPrincipal, id);
    }

    @Override
    public OrganizationalUnitDistinctView reactivate(final UserPrincipal userPrincipal,
                                                     final UUID id,
                                                     final OrganizationalUnitReactivationRecord record) {
        rlsInterceptor.securize(userPrincipal);

        ensureOrganizationalUnitExists(id);
        OrganizationalUnitStatus status = loadStatus(id);

        organizationalUnitReactivationValidator.validate(status, record, id);

        // A scheduled (not-yet-started) suspension is cancelled outright, since ending it at now would
        // produce an invalid range; an already-started one is simply ended now. Its reason fields are cleared.
        OffsetDateTime now = OffsetDateTime.now();
        OffsetDateTime suspensionStart = commonMapper.startOf(status.getSuspensionPeriod());
        if (suspensionStart != null && suspensionStart.isAfter(now)) {
            status.setSuspensionPeriod(null);
        } else {
            status.setSuspensionPeriod(commonMapper.toRange(new PeriodRecord(suspensionStart, now)));
        }

        status.setSuspensionReason(null);
        status.setSuspensionSubreason(null);
        status.setSuspensionComment(null);
        organizationalUnitStatusMapper.applyReactivation(status, record, userPrincipal.getId());
        organizationalUnitStatusRepository.saveAndFlush(status);

        return findViewById(userPrincipal, id);
    }

    /**
     * Ensures the organizational unit with the given identifier exists.
     *
     * @param id the organizational unit UUID
     * @throws ApiException with key {@code error.organizational.unit.not_found} (HTTP 404) when absent
     */
    private void ensureOrganizationalUnitExists(final UUID id) {
        if (!organizationalUnitRepository.existsById(id)) {
            throw new ApiException(
                HttpStatus.NOT_FOUND.value(),
                I18nMessage.of("error.organizational.unit.not_found", Map.of("id", id.toString()))
            );
        }
    }

    /**
     * Loads the persisted {@link OrganizationalUnitStatus} of an organizational unit, or throws a 404
     * when absent.
     *
     * @param id the organizational unit UUID
     * @return the persisted status
     * @throws ApiException with key {@code error.organizational.unit.status.not_found} (HTTP 404)
     */
    private OrganizationalUnitStatus loadStatus(final UUID id) {
        return organizationalUnitStatusRepository.findByOrganizationalUnitId(id)
            .orElseThrow(() -> new ApiException(
                HttpStatus.NOT_FOUND.value(),
                I18nMessage.of("error.organizational.unit.status.not_found",
                    Map.of("id", id.toString()))
            ));
    }
}
