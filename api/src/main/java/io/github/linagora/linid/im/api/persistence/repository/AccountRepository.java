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

package io.github.linagora.linid.im.api.persistence.repository;

import io.github.linagora.linid.im.api.persistence.model.Account;
import io.github.linagora.linid.im.api.persistence.model.AccountSearchResultProjection;
import jakarta.persistence.LockModeType;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.JpaSpecificationExecutor;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.Optional;
import java.util.UUID;

/**
 * Spring Data JPA repository for {@link Account}.
 *
 * <p>Extends {@link JpaSpecificationExecutor} to support dynamic filtering
 * via {@code spring-query-filter} specifications.</p>
 */
public interface AccountRepository extends JpaRepository<Account, UUID>,
    JpaSpecificationExecutor<Account> {
    /**
     * Retrieves an {@link Account} associated with the given email address.
     *
     * @param email the email address used to search for the account
     * @return an {@link Optional} containing the matching {@link Account} if found,
     * or {@link Optional#empty()} if no account exists for the given email
     */
    Optional<Account> findAccountByEmail(String email);

    /**
     * Retrieves an {@link Account} associated with the given external identifier.
     *
     * @param externalId the external identifier used to search for the account
     * @return an {@link Optional} containing the matching {@link Account} if found,
     * or {@link Optional#empty()} if no account exists for the given external identifier
     */
    Optional<Account> findAccountByExternalId(String externalId);

    /**
     * Finds an account and locks it for update. PostgreSQL applies the UPDATE policies of the row-level security to a
     * row locked for update: the account is not returned when the caller can read it but not change it.
     *
     * @param id the identifier of the account
     * @return the locked account, or empty when it does not exist or the caller cannot change it
     */
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("SELECT a FROM Account a WHERE a.id = :id")
    Optional<Account> findForUpdateById(@Param("id") UUID id);

    /**
     * Finds a page of the accounts, among all of them, whose first name, last name or email contains the term, case
     * ignored, or of all the accounts when the term is null, sorted by last name, first name, email, then identifier.
     * Returns none when the caller may not search accounts.
     *
     * @param term     the text to find, matched literally, or null to find every account
     * @param pageable the page to return; its sort must be empty, the query fixing the order
     * @return a page of the identity of the accounts found
     */
    // CAST: a null parameter is bound without type, which matches no signature of search_accounts().
    @Query(value = "SELECT act_id AS id, firstname, lastname, email FROM search_accounts(CAST(:term AS TEXT)) "
        + "ORDER BY lastname, firstname, email, act_id",
        countQuery = "SELECT count(*) FROM search_accounts(CAST(:term AS TEXT))",
        nativeQuery = true)
    Page<AccountSearchResultProjection> search(@Param("term") String term, Pageable pageable);

    /**
     * Tells whether an account exists, whether or not row-level security lets the caller read it, when the caller may
     * search accounts: an account found by a search can then be attached, named manager or given global roles. False
     * for any other caller.
     *
     * @param id the identifier of the account
     * @return true when the account exists and the caller may search accounts
     */
    @Query(value = "SELECT account_exists(:id)", nativeQuery = true)
    boolean accountExists(@Param("id") UUID id);
}
