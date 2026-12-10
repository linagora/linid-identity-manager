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

import io.github.linagora.linid.im.api.persistence.model.Application;
import jakarta.persistence.LockModeType;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.JpaSpecificationExecutor;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

/**
 * Spring Data JPA repository for {@link Application}.
 *
 * <p>Extends {@link JpaSpecificationExecutor} to support dynamic filtering
 * via {@code spring-query-filter} specifications.</p>
 */
public interface ApplicationRepository extends JpaRepository<Application, UUID>,
    JpaSpecificationExecutor<Application> {

    /**
     * Retrieves an {@link Application} associated with the given code.
     *
     * @param code the code used to search for the application
     * @return an {@link Optional} containing the matching {@link Application} if found,
     * or {@link Optional#empty()} if no application exists for the given code
     */
    Optional<Application> findByCode(String code);

    /**
     * Retrieves all applications that require deployment to OPA.
     *
     * <p>An application requires deployment when it has a generated policy script but has not been deployed yet
     * (or has been reset for redeployment), i.e. {@code deployed_at IS NULL AND script IS NOT NULL}.</p>
     *
     * @return the list of applications pending deployment
     */
    List<Application> findByDeployedAtIsNullAndScriptIsNotNull();

    /**
     * Finds an application and locks it for update. PostgreSQL applies the UPDATE policies of the row-level security to
     * a row locked for update: the application is not returned when the caller can read it but not change it.
     *
     * @param id the identifier of the application
     * @return the locked application, or empty when it does not exist or the caller cannot change it
     */
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    Optional<Application> findForUpdateById(UUID id);

    /**
     * Updates the OPA policy fields of an application directly, bypassing Hibernate's version-managed entity
     * save path which is incompatible with {@code @DynamicInsert} + {@code @Version} + {@code @Generated} in
     * Hibernate 7.4.x.
     *
     * @param id       the application UUID
     * @param script   the new OPA Rego policy script
     * @param checksum the SHA-256 checksum of the script
     * @return the number of updated rows: 0 when the application no longer exists or when the row-level security
     *     policies forbid the caller to change it
     */
    @Modifying(clearAutomatically = true)
    @Query(
        "UPDATE Application a SET a.script = :script, a.scriptChecksum = :checksum, a.deployedAt = null"
            + " WHERE a.id = :id"
    )
    int updatePolicy(@Param("id") UUID id, @Param("script") String script, @Param("checksum") String checksum);
}
