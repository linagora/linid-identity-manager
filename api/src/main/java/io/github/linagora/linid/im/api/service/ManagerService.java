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
import io.github.linagora.linid.im.api.persistence.model.ManagedResourceTypeEnum;
import io.github.linagora.linid.im.api.persistence.model.Manager;
import io.github.linagora.linid.im.api.persistence.model.ManagerView;
import io.github.linagora.linid.im.api.persistence.model.ManagerViewQueryFilterDto;
import java.util.UUID;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;

/**
 * Service interface for the managers of the organizational units, groups and applications.
 *
 * <p>A manager does not need to be attached to the organizational unit as an account, nor to be a member of the
 * group.</p>
 */
public interface ManagerService {

    /**
     * Retrieves a paginated list of the managers of a resource matching the provided filters.
     *
     * @param userPrincipal the authenticated user performing the request
     * @param resourceType  the type of the managed resource
     * @param resourceId    the identifier of the organizational unit, group or application
     * @param filters       filtering criteria applied to the query; its resource filter is set to the resource, and
     *                      the managers of another type of resource sharing its identifier are left out
     * @param pageable      pagination and sorting parameters
     * @return a page of {@link ManagerView}
     */
    Page<ManagerView> findAll(UserPrincipal userPrincipal,
                              ManagedResourceTypeEnum resourceType,
                              UUID resourceId,
                              ManagerViewQueryFilterDto filters,
                              Pageable pageable);

    /**
     * Adds an account as a manager of a resource.
     *
     * @param userPrincipal the authenticated user performing the operation
     * @param resourceType  the type of the managed resource
     * @param resourceId    the identifier of the organizational unit, group or application
     * @param record        the payload holding the identifier of the account to add as a manager
     * @return the created {@link Manager}
     */
    Manager add(UserPrincipal userPrincipal,
                ManagedResourceTypeEnum resourceType,
                UUID resourceId,
                ManagerRecord record);

    /**
     * Removes a manager from a resource.
     *
     * <p>A manager can remove themselves, and the last manager of a resource can be removed.</p>
     *
     * @param userPrincipal the authenticated user performing the operation
     * @param resourceType  the type of the managed resource
     * @param resourceId    the identifier of the organizational unit, group or application
     * @param accountId     the identifier of the manager account
     */
    void remove(UserPrincipal userPrincipal,
                ManagedResourceTypeEnum resourceType,
                UUID resourceId,
                UUID accountId);
}
