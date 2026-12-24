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

import io.github.linagora.linid.im.api.model.account.AccountMapper;
import io.github.linagora.linid.im.api.model.account.AccountRecord;
import io.github.linagora.linid.im.api.model.account.AccountUpdateRecord;
import io.github.linagora.linid.im.api.model.lifecycle.LifecycleMapper;
import io.github.linagora.linid.im.api.model.user.UserPermissionsDTO;
import io.github.linagora.linid.im.api.model.user.UserPrincipal;
import io.github.linagora.linid.im.api.persistence.interceptor.RlsInterceptor;
import io.github.linagora.linid.im.api.persistence.model.Account;
import io.github.linagora.linid.im.api.persistence.model.AccountDistinctView;
import io.github.linagora.linid.im.api.persistence.model.AccountGroupView;
import io.github.linagora.linid.im.api.persistence.model.AccountGroupViewQueryFilterDto;
import io.github.linagora.linid.im.api.persistence.model.AccountOrganizationalUnitView;
import io.github.linagora.linid.im.api.persistence.model.AccountOrganizationalUnitViewQueryFilterDto;
import io.github.linagora.linid.im.api.persistence.model.AccountSearchResultProjection;
import io.github.linagora.linid.im.api.persistence.model.AccountView;
import io.github.linagora.linid.im.api.persistence.model.AccountViewQueryFilterDto;
import io.github.linagora.linid.im.api.persistence.model.GlobalRoleEnum;
import io.github.linagora.linid.im.api.persistence.model.Lifecycle;
import io.github.linagora.linid.im.api.persistence.model.OrganizationalUnitAccount;
import io.github.linagora.linid.im.api.persistence.repository.AccountDistinctViewRepository;
import io.github.linagora.linid.im.api.persistence.repository.AccountGroupViewRepository;
import io.github.linagora.linid.im.api.persistence.repository.AccountOrganizationalUnitViewRepository;
import io.github.linagora.linid.im.api.persistence.repository.AccountRepository;
import io.github.linagora.linid.im.api.persistence.repository.LifecycleRepository;
import io.github.linagora.linid.im.api.persistence.repository.OrganizationalUnitAccountRepository;
import io.github.linagora.linid.im.api.persistence.repository.OrganizationalUnitRepository;
import io.github.linagora.linid.im.api.persistence.repository.RoleRepository;
import io.github.linagora.linid.im.api.service.validation.AccountCreationValidator;
import io.github.linagora.linid.im.corelib.exception.ApiException;
import io.github.linagora.linid.im.corelib.i18n.I18nMessage;
import io.github.zorin95670.executor.SpringQueryExecutor;
import io.github.zorin95670.specification.SpringQueryFilterSpecification;
import java.util.Map;
import java.util.Objects;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.apache.commons.lang3.StringUtils;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

import static io.github.linagora.linid.im.api.service.DataIntegrityViolations.UNIQUE_VIOLATION;
import static io.github.linagora.linid.im.api.service.DataIntegrityViolations.hasSqlState;

/**
 * Implementation of {@link AccountService}.
 *
 * <p>Handles account CRUD operations and dynamic filtering via {@code spring-query-filter}.</p>
 */
@Service
@RequiredArgsConstructor
@Transactional
public class AccountServiceImpl implements AccountService {

    /**
     * Fewest characters of a search term, once trimmed.
     */
    private static final int SEARCH_TERM_MIN_LENGTH = 2;

    /**
     * Most characters of a search term, once trimmed.
     */
    private static final int SEARCH_TERM_MAX_LENGTH = 100;

    /**
     * Global roles whose holders name other accounts, and so may search any of them: the administrators manager and
     * the accounts, organizational units, groups and applications administrators. The roles administrators and the
     * auditors name nobody. Matches the roles of the can_search_accounts() database function.
     */
    private static final Set<String> SEARCHING_GLOBAL_ROLES = Set.of(
        GlobalRoleEnum.ADMINISTRATORS_MANAGER.name(),
        GlobalRoleEnum.ACCOUNTS_ADMIN.name(),
        GlobalRoleEnum.ORGANIZATIONAL_UNITS_ADMIN.name(),
        GlobalRoleEnum.GROUPS_ADMIN.name(),
        GlobalRoleEnum.APPLICATIONS_ADMIN.name()
    );

    /**
     * Repository for account persistence operations.
     */
    private final AccountRepository accountRepository;

    /**
     * Repository for read-only account view operations, supporting dynamic filtering.
     */
    private final AccountDistinctViewRepository accountDistinctViewRepository;

    /**
     * Repository creating the lifecycle of a newly created account.
     */
    private final LifecycleRepository lifecycleRepository;

    /**
     * Repository for organizational unit account link persistence operations.
     */
    private final OrganizationalUnitAccountRepository organizationalUnitAccountRepository;

    /**
     * Repository for read-only account organizational unit view operations, supporting dynamic filtering.
     */
    private final AccountOrganizationalUnitViewRepository accountOrganizationalUnitViewRepository;

    /**
     * Repository for read-only account group view operations, supporting dynamic filtering.
     */
    private final AccountGroupViewRepository accountGroupViewRepository;

    /**
     * Repository for organizational unit persistence operations.
     */
    private final OrganizationalUnitRepository organizationalUnitRepository;

    /**
     * Repository used to check the existence of the functional role held by a created account.
     */
    private final RoleRepository roleRepository;

    /**
     * Mapper for converting account records into {@link Account} entities.
     */
    private final AccountMapper accountMapper;

    /**
     * Mapper creating the initial lifecycle entity for a newly created account.
     */
    private final LifecycleMapper lifecycleMapper;

    /**
     * Validator enforcing the business rules of the account creation flow.
     */
    private final AccountCreationValidator accountCreationValidator;

    /**
     * Executor used to build and execute dynamic Spring Data JPA queries.
     */
    private final SpringQueryExecutor executor;

    /**
     * Interceptor setting the RLS context of the calling user for the current transaction.
     */
    private final RlsInterceptor rlsInterceptor;

    /**
     * Service reading the permissions of the caller, to tell whether they may search accounts.
     */
    private final UserPermissionService userPermissionService;

    @Override
    public Account create(final UserPrincipal userPrincipal, final AccountRecord account) {
        rlsInterceptor.securize(userPrincipal);

        accountCreationValidator.validate(account);

        if (account.roleId() != null && !roleRepository.existsById(account.roleId())) {
            throw new ApiException(
                HttpStatus.NOT_FOUND.value(),
                I18nMessage.of("error.role.not_found", Map.of("id", account.roleId().toString()))
            );
        }

        Account entity = accountMapper.toAccount(account, userPrincipal);

        Account createdAccount = accountRepository.save(entity);

        Lifecycle lifecycle = lifecycleMapper.toAccountLifecycle(account, userPrincipal, createdAccount);
        lifecycleRepository.save(lifecycle);

        if (account.organizationalUnit() == null) {
            return createdAccount;
        }

        OrganizationalUnitAccount ouAccount = OrganizationalUnitAccount.builder()
            .organizationalUnitId(account.organizationalUnit())
            .accountId(createdAccount.getId())
            .roleId(account.roleId())
            .createdBy(userPrincipal.getId())
            .updatedBy(userPrincipal.getId())
            .build();
        organizationalUnitAccountRepository.save(ouAccount);

        return createdAccount;
    }

    @Override
    @Transactional(readOnly = true)
    public Page<AccountDistinctView> findAll(final UserPrincipal userPrincipal,
                                             final AccountViewQueryFilterDto filters,
                                             final Pageable pageable) {
        rlsInterceptor.securize(userPrincipal);

        var specification = new SpringQueryFilterSpecification<>(AccountView.class, filters);

        return executor.findDistinctPageEntities(
            AccountView.class,
            AccountDistinctView.class,
            specification,
            pageable
        );
    }

    @Override
    @Transactional(readOnly = true)
    public Page<AccountOrganizationalUnitView> findAllOrganizationalUnits(
        final UserPrincipal userPrincipal,
        final AccountOrganizationalUnitViewQueryFilterDto filters,
        final Pageable pageable) {
        rlsInterceptor.securize(userPrincipal);

        var specification = new SpringQueryFilterSpecification<>(AccountOrganizationalUnitView.class, filters);

        return accountOrganizationalUnitViewRepository.findAll(specification, pageable);
    }

    @Override
    @Transactional(readOnly = true)
    public Page<AccountGroupView> findAllGroups(
        final UserPrincipal userPrincipal,
        final AccountGroupViewQueryFilterDto filters,
        final Pageable pageable) {
        rlsInterceptor.securize(userPrincipal);

        var specification = new SpringQueryFilterSpecification<>(AccountGroupView.class, filters);

        return accountGroupViewRepository.findAll(specification, pageable);
    }

    @Override
    @Transactional(readOnly = true)
    public AccountDistinctView findById(final UserPrincipal userPrincipal, final UUID id) {
        rlsInterceptor.securize(userPrincipal);

        return accountDistinctViewRepository.findFirstById(id)
            .orElseThrow(() -> new ApiException(
                HttpStatus.NOT_FOUND.value(),
                I18nMessage.of("error.account.not_found", Map.of("id", id.toString()))
            ));
    }

    @Override
    @Transactional(readOnly = true)
    public Page<AccountSearchResultProjection> search(final UserPrincipal userPrincipal, final String term,
                                                     final Pageable pageable) {
        var raw = Objects.requireNonNullElse(term, "");
        // PostgreSQL rejects a NUL character with an error: refuse every control character as a bad request instead.
        // Checked before strip(), which would remove tabs and line breaks and turn such a term into a search of all.
        if (raw.chars().anyMatch(Character::isISOControl)) {
            throw new ApiException(HttpStatus.BAD_REQUEST.value(),
                I18nMessage.of("error.account.search.term_control_character"));
        }

        var trimmed = raw.strip();
        // Counts characters, not UTF-16 units: an emoji is one character.
        var length = trimmed.codePointCount(0, trimmed.length());

        // An empty term finds every account: only a term the caller typed has to be long enough.
        if ((length > 0 && length < SEARCH_TERM_MIN_LENGTH) || length > SEARCH_TERM_MAX_LENGTH) {
            throw new ApiException(
                HttpStatus.BAD_REQUEST.value(),
                I18nMessage.of("error.account.search.term_length",
                    Map.of("min", SEARCH_TERM_MIN_LENGTH, "max", SEARCH_TERM_MAX_LENGTH))
            );
        }

        if (!canSearchAccounts(userPermissionService.findByUser(userPrincipal))) {
            throw new ApiException(HttpStatus.FORBIDDEN.value(), I18nMessage.of("error.access.denied"));
        }

        rlsInterceptor.securize(userPrincipal);

        // The query fixes the order: a sort asked by the caller would be appended after it.
        return accountRepository.search(StringUtils.defaultIfEmpty(trimmed, null),
            PageRequest.of(pageable.getPageNumber(), pageable.getPageSize()));
    }

    /**
     * Tells whether the caller names other accounts, and so may search any of them: the SUPER_ADMIN, the
     * administrators manager, the accounts, organizational units, groups and applications administrators, and the
     * managers of an organizational unit, a group or an application.
     *
     * @param permissions the permissions of the caller
     * @return true when the caller may search accounts
     */
    private static boolean canSearchAccounts(final UserPermissionsDTO permissions) {
        return permissions.isSuperAdmin()
            || permissions.getGlobalRoles().stream().anyMatch(SEARCHING_GLOBAL_ROLES::contains)
            || !permissions.getOrganizationalUnitIds().isEmpty()
            || !permissions.getGroupIds().isEmpty()
            || !permissions.getApplicationIds().isEmpty();
    }

    @Override
    @Transactional(readOnly = true)
    public void existsById(final UserPrincipal userPrincipal, final UUID id) {
        rlsInterceptor.securize(userPrincipal);

        if (accountRepository.existsById(id)) {
            return;
        }

        throw new ApiException(
            HttpStatus.NOT_FOUND.value(),
            I18nMessage.of("error.account.not_found", Map.of("id", id.toString()))
        );
    }

    @Override
    @Transactional(readOnly = true)
    public void existsAsReference(final UserPrincipal userPrincipal, final UUID id) {
        rlsInterceptor.securize(userPrincipal);

        if (accountRepository.existsById(id) || accountRepository.accountExists(id)) {
            return;
        }

        throw new ApiException(
            HttpStatus.NOT_FOUND.value(),
            I18nMessage.of("error.account.not_found", Map.of("id", id.toString()))
        );
    }

    @Override
    public void ensureChangeable(final UserPrincipal userPrincipal, final UUID id) {
        rlsInterceptor.securize(userPrincipal);

        existsById(userPrincipal, id);

        if (accountRepository.findForUpdateById(id).isEmpty()) {
            throw new ApiException(HttpStatus.FORBIDDEN.value(), I18nMessage.of("error.access.denied"));
        }
    }

    @Override
    public AccountDistinctView update(final UserPrincipal userPrincipal,
                                      final UUID accountId,
                                      final AccountUpdateRecord record) {
        rlsInterceptor.securize(userPrincipal);

        Account account = accountRepository.findById(accountId)
            .orElseThrow(() -> new ApiException(
                HttpStatus.NOT_FOUND.value(),
                I18nMessage.of("error.account.not_found", Map.of("id", accountId.toString()))
            ));

        accountRepository.findAccountByEmail(record.email())
            .filter(other -> !other.getId().equals(accountId))
            .ifPresent(other -> {
                throw emailAlreadyUsed(record.email());
            });

        accountMapper.applyUpdate(account, record, userPrincipal.getId());

        // The check above only finds the accounts that the caller can read, while the unique constraint covers all of
        // them; a concurrent request can also take the email after the check.
        try {
            accountRepository.saveAndFlush(account);
        } catch (DataIntegrityViolationException e) {
            if (hasSqlState(e, UNIQUE_VIOLATION)) {
                throw emailAlreadyUsed(record.email());
            }

            throw e;
        }

        return findById(userPrincipal, accountId);
    }

    /**
     * Builds the error of an email already used by another account.
     *
     * @param email the email already used
     * @return the API exception with HTTP 400 status
     */
    private ApiException emailAlreadyUsed(final String email) {
        return new ApiException(
            HttpStatus.BAD_REQUEST.value(),
            I18nMessage.of("error.account.email_already_used", Map.of("email", email))
        );
    }

    @Override
    public void deleteById(final UserPrincipal userPrincipal, final UUID id) {
        rlsInterceptor.securize(userPrincipal);

        findById(userPrincipal, id);
        accountRepository.deleteById(id);
    }

    @Override
    @Transactional(readOnly = true, propagation = Propagation.REQUIRES_NEW)
    public Optional<Account> getAccountByExternalId(final String externalId) {
        if (StringUtils.isBlank(externalId)) {
            return Optional.empty();
        }

        rlsInterceptor.securizeAsSystem();

        return accountRepository.findAccountByExternalId(externalId);
    }
}
