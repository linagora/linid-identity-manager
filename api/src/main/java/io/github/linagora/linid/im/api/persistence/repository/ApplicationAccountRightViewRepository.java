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

import io.github.linagora.linid.im.api.persistence.model.ApplicationAccountRightView;
import java.util.UUID;
import org.jspecify.annotations.NonNull;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.domain.Specification;
import org.springframework.data.jpa.repository.JpaSpecificationExecutor;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.Repository;
import org.springframework.data.repository.query.Param;

/**
 * Read-only Spring Data repository for {@link ApplicationAccountRightView}.
 *
 * <p>Exposes only read operations, since {@link ApplicationAccountRightView} is backed by a database view, always
 * read with the identifier of its application.</p>
 */
public interface ApplicationAccountRightViewRepository
    extends Repository<ApplicationAccountRightView, UUID>, JpaSpecificationExecutor<ApplicationAccountRightView> {

    /**
     * Finds the computed rights matching the given specification and pageable.
     *
     * @param specification the specification to filter the computed rights, which must restrict the application.
     * @param pageable      the pagination information.
     * @return a page of the computed rights matching the specification.
     */
    @Override
    @NonNull
    Page<ApplicationAccountRightView> findAll(@NonNull Specification<ApplicationAccountRightView> specification,
                                              @NonNull Pageable pageable);

    /**
     * Tells whether the caller reads the computed rights on an application from the application side: the
     * SUPER_ADMIN, the applications administrators and auditors, and the managers of the application.
     *
     * @param applicationId the identifier of the application
     * @return true when the caller reads the computed rights on the application
     */
    @Query(value = "SELECT reads_application_rights(:applicationId)", nativeQuery = true)
    boolean readsApplicationRights(@Param("applicationId") UUID applicationId);
}
