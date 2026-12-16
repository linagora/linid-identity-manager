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

import io.github.linagora.linid.im.api.persistence.model.ManagedResourceTypeEnum;
import io.github.linagora.linid.im.api.persistence.model.Manager;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

/**
 * Spring Data JPA repository for {@link Manager}.
 *
 * <p>Extends {@link JpaRepository} to support CRUD operations. Dynamic filtering is not exposed
 * here: the managers are read through the {@code ManagerView} projection, which carries the
 * {@code spring-query-filter} support.</p>
 */
public interface ManagerRepository extends JpaRepository<Manager, UUID> {

    /**
     * Finds the manager record of the given account on the given resource, if any.
     *
     * <p>The type is part of the lookup: an organizational unit, a group and an application can share an
     * identifier chosen by hand (scripts, seeds).</p>
     *
     * @param resourceType the type of the managed resource
     * @param resourceId   the identifier of the organizational unit, group or application
     * @param accountId    the account identifier
     * @return the manager record, or empty when the account is not a manager of the resource
     */
    Optional<Manager> findByResourceTypeAndResourceIdAndAccountId(ManagedResourceTypeEnum resourceType,
                                                                  UUID resourceId,
                                                                  UUID accountId);

    /**
     * Checks whether the given account is already a manager of the given resource.
     *
     * @param resourceType the type of the managed resource
     * @param resourceId   the identifier of the organizational unit, group or application
     * @param accountId    the account identifier
     * @return {@code true} when the manager record exists
     */
    boolean existsByResourceTypeAndResourceIdAndAccountId(ManagedResourceTypeEnum resourceType,
                                                          UUID resourceId,
                                                          UUID accountId);

    /**
     * Checks whether the given account is a manager of the given organizational unit or of one of its ancestors,
     * read from the closure table.
     *
     * @param accountId            the account identifier
     * @param organizationalUnitId the organizational unit identifier
     * @return {@code true} when the account manages the organizational unit or one of its ancestors
     */
    @Query("SELECT COUNT(m) > 0 FROM Manager m"
        + " JOIN OrganizationalUnitClosure c ON c.ancestorId = m.organizationalUnitId"
        + " WHERE c.descendantId = :organizationalUnitId AND m.accountId = :accountId")
    boolean isManagerOfOrganizationalUnitOrAncestor(@Param("accountId") UUID accountId,
                                                    @Param("organizationalUnitId") UUID organizationalUnitId);

    /**
     * Deletes the manager record with the given identifier, and tells how many rows were deleted. None is deleted when
     * the row no longer exists, or when the row-level security policies forbid the caller to delete it.
     *
     * @param id the identifier of the manager record
     * @return the number of deleted rows, 0 or 1
     */
    @Modifying
    @Query("DELETE FROM Manager m WHERE m.id = :id")
    int deleteManagerById(@Param("id") UUID id);
}
