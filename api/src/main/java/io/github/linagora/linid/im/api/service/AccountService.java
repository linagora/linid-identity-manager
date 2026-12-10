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

import io.github.linagora.linid.im.api.model.account.AccountActivationRecord;
import io.github.linagora.linid.im.api.model.account.AccountDeactivationRecord;
import io.github.linagora.linid.im.api.model.account.AccountReactivationRecord;
import io.github.linagora.linid.im.api.model.account.AccountRecord;
import io.github.linagora.linid.im.api.model.account.AccountSuspensionRecord;
import io.github.linagora.linid.im.api.model.account.AccountUpdateRecord;
import io.github.linagora.linid.im.api.model.account.AccountValidityRecord;
import io.github.linagora.linid.im.api.model.user.UserPrincipal;
import io.github.linagora.linid.im.api.persistence.model.Account;
import io.github.linagora.linid.im.api.persistence.model.AccountDistinctView;
import io.github.linagora.linid.im.api.persistence.model.AccountGroupView;
import io.github.linagora.linid.im.api.persistence.model.AccountGroupViewQueryFilterDto;
import io.github.linagora.linid.im.api.persistence.model.AccountOrganizationalUnitView;
import io.github.linagora.linid.im.api.persistence.model.AccountOrganizationalUnitViewQueryFilterDto;
import io.github.linagora.linid.im.api.persistence.model.AccountSearchResultProjection;
import io.github.linagora.linid.im.api.persistence.model.AccountViewQueryFilterDto;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;

import java.util.Optional;
import java.util.UUID;

/**
 * Service interface for account management operations.
 */
public interface AccountService {

    /**
     * Creates a new account from the given request.
     *
     * <p> Business rules enforced (delegated to {@code AccountCreationValidator}):</p>
     * <ul>
     *   <li>The validity period must exist with a non-null start.</li>
     *   <li>The validity period's start must be greater than or equal to {@code now()}.</li>
     *   <li>A functional role is given only with an organizational unit.</li>
     * </ul>
     *
     * <p>The account is attached to the organizational unit, with the functional role, only when an organizational
     * unit is given.</p>
     *
     * @param userPrincipal the authenticated user
     * @param account       the account creation record
     * @return the created account entity
     */
    Account create(UserPrincipal userPrincipal, AccountRecord account);

    /**
     * Retrieves a paginated list of accounts, optionally filtered.
     *
     * @param userPrincipal the authenticated user
     * @param filters       generated filter DTO from query parameters
     * @param pageable      pagination information
     * @return a page of account entities
     */
    Page<AccountDistinctView> findAll(UserPrincipal userPrincipal,
                                      AccountViewQueryFilterDto filters,
                                      Pageable pageable);

    /**
     * Retrieves a paginated list of the organizational units the account is attached to.
     *
     * @param userPrincipal the authenticated user
     * @param filters       generated filter DTO from query parameters
     * @param pageable      pagination information
     * @return a page of {@link AccountOrganizationalUnitView}
     */
    Page<AccountOrganizationalUnitView> findAllOrganizationalUnits(
        UserPrincipal userPrincipal,
        AccountOrganizationalUnitViewQueryFilterDto filters,
        Pageable pageable);

    /**
     * Retrieves a paginated list of the groups the account is attached to.
     *
     * @param userPrincipal the authenticated user
     * @param filters       generated filter DTO from query parameters
     * @param pageable      pagination information
     * @return a page of {@link AccountGroupView}
     */
    Page<AccountGroupView> findAllGroups(
        UserPrincipal userPrincipal,
        AccountGroupViewQueryFilterDto filters,
        Pageable pageable);

    /**
     * Retrieves an account by its unique identifier.
     *
     * @param userPrincipal the authenticated user
     * @param id            the account UUID
     * @return the account entity
     */
    AccountDistinctView findById(UserPrincipal userPrincipal, UUID id);

    /**
     * Searches a page of the accounts, among all of them, whose first name, last name or email contains the term, case
     * ignored, or of all the accounts when the term is missing, empty or only spaces, sorted by last name, first name,
     * then email. Row-level security does not limit the search: the accounts found expose their identity only.
     *
     * @param userPrincipal the authenticated user
     * @param term          the text to find, trimmed before the search, or null to find every account
     * @param pageable      the page to return; its sort is ignored
     * @return a page of the identity of the accounts found
     * @throws io.github.linagora.linid.im.corelib.exception.ApiException with status {@code 400} when the trimmed term
     *     holds a single character, more than 100 characters or a control character, and {@code 403} when the caller
     *     is neither the SUPER_ADMIN, the administrators manager, an accounts, organizational units, groups or
     *     applications administrator nor a manager
     */
    Page<AccountSearchResultProjection> search(UserPrincipal userPrincipal, String term, Pageable pageable);

    /**
     * Checks whether an account exists for the given identifier.
     *
     * @param userPrincipal the authenticated user
     * @param id            the account UUID
     */
    void existsById(UserPrincipal userPrincipal, UUID id);

    /**
     * Checks that an account exists before it is attached, named manager, or its global roles granted, listed or
     * revoked: the account must be one the caller reads or, when the caller may search accounts, any account.
     * Unlike {@link #existsById}, it finds an account hidden by RLS for such a caller, without giving access to it.
     *
     * @param userPrincipal the authenticated user
     * @param id            the account UUID
     * @throws io.github.linagora.linid.im.corelib.exception.ApiException with status {@code 404} when the account
     *     does not exist, or when the caller neither reads it nor may search accounts
     */
    void existsAsReference(UserPrincipal userPrincipal, UUID id);

    /**
     * Checks that the caller can change the account, before an operation that the database cannot refuse itself, such
     * as a recomputation of its rights by sync-api.
     *
     * @param userPrincipal the authenticated user
     * @param id            the account UUID
     * @throws io.github.linagora.linid.im.corelib.exception.ApiException with status {@code 404} when the caller cannot
     *     read the account, and {@code 403} when they cannot change it
     */
    void ensureChangeable(UserPrincipal userPrincipal, UUID id);

    /**
     * Updates the editable attributes ({@code lastname}, {@code firstname}, {@code email} and, when
     * provided, {@code extraParameters}) of the account with the given identifier. An email already
     * used by another account is rejected with an HTTP 400 error.
     *
     * @param userPrincipal the authenticated user
     * @param accountId     the account UUID
     * @param record        the update request record
     * @return the refreshed account view
     */
    AccountDistinctView update(UserPrincipal userPrincipal, UUID accountId, AccountUpdateRecord record);

    /**
     * Deletes an account by its unique identifier.
     *
     * @param userPrincipal the authenticated user
     * @param id            the account UUID
     */
    void deleteById(UserPrincipal userPrincipal, UUID id);

    /**
     * Retrieves the {@link Account} associated with the given external identifier.
     *
     * <p>The authentication flow matches it against the {@code sub} claim of the access token, so the
     * comparison is exact: an OIDC subject is case-sensitive.</p>
     *
     * <p>The caller is not known yet at this point, so the account is read in a system RLS context: only call it
     * outside of a transaction started for a user.</p>
     *
     * @param externalId the external identifier used to look up the account
     * @return an {@link Optional} containing the matching {@link Account} if found,
     * or {@link Optional#empty()} if the identifier is blank or no account carries it
     */
    Optional<Account> getAccountByExternalId(String externalId);

    /**
     * Suspends the account with the given identifier, either immediately or as a scheduled suspension,
     * after enforcing the business rules delegated to {@code AccountSuspensionValidator}.
     *
     * @param userPrincipal the authenticated user
     * @param accountId     the account UUID
     * @param record        the suspension request (suspension period and reason fields)
     * @return the refreshed account view
     */
    AccountDistinctView suspend(UserPrincipal userPrincipal, UUID accountId, AccountSuspensionRecord record);

    /**
     * Deactivates the account with the given identifier (sets its validity period end), either
     * immediately or as a scheduled deactivation, after enforcing the business rules delegated to
     * {@code AccountDeactivationValidator}.
     *
     * @param userPrincipal the authenticated user
     * @param accountId     the account UUID
     * @param record        the deactivation request (deactivation timestamp and reason fields)
     * @return the refreshed account view
     */
    AccountDistinctView deactivate(UserPrincipal userPrincipal, UUID accountId, AccountDeactivationRecord record);

    /**
     * Reactivates the account with the given identifier (lifts its suspension), after enforcing the
     * business rules delegated to {@code AccountReactivationValidator}.
     *
     * @param userPrincipal the authenticated user
     * @param accountId     the account UUID
     * @param record        the reactivation request (mandatory justification comment)
     * @return the refreshed account view
     */
    AccountDistinctView reactivate(UserPrincipal userPrincipal, UUID accountId, AccountReactivationRecord record);

    /**
     * Schedules the validity period start of the account with the given identifier, after enforcing
     * the business rules delegated to {@code AccountValidityValidator}. The existing validity period
     * end is preserved. This is distinct from {@link #updateActivation} which records the
     * {@code activationAt} timestamp.
     *
     * @param userPrincipal the authenticated user
     * @param accountId     the account UUID
     * @param record        the validity request (validity period start)
     * @return the refreshed account view
     */
    AccountDistinctView updateValidity(UserPrincipal userPrincipal, UUID accountId, AccountValidityRecord record);

    /**
     * Sets the {@code activationAt} timestamp of the account with the given identifier.
     *
     * <p>Business rules enforced (delegated to {@code AccountActivationValidator}):</p>
     * <ul>
     *   <li>The current {@code activationAt} must be {@code null}.</li>
     *   <li>The validity period must exist with a non-null start.</li>
     *   <li>The validity period's start must be less than or equal to {@code now()}.</li>
     *   <li>The provided {@code activationAt} must be greater than or equal to the validity start.</li>
     *   <li>The provided {@code activationAt} must be less than or equal to {@code now()}.</li>
     * </ul>
     *
     * @param userPrincipal the authenticated user
     * @param accountId     the account UUID
     * @param record        the activation request carrying the new {@code activationAt}
     * @return the refreshed account view
     */
    AccountDistinctView updateActivation(UserPrincipal userPrincipal, UUID accountId, AccountActivationRecord record);
}
