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

import io.github.linagora.linid.im.api.model.user.UserPrincipal;
import io.github.linagora.linid.im.api.persistence.model.AccountApplicationRightView;
import io.github.linagora.linid.im.api.persistence.model.AccountApplicationRightViewQueryFilterDto;
import io.github.linagora.linid.im.api.persistence.model.ApplicationAccountRightView;
import io.github.linagora.linid.im.api.persistence.model.ApplicationAccountRightViewQueryFilterDto;
import java.util.List;
import java.util.UUID;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;

/**
 * Service reading the rights that sync-api computed for the accounts on the applications.
 */
public interface ComputedRightService {

    /**
     * Retrieves the computed rights of an account on the applications, without the claims.
     *
     * @param userPrincipal the authenticated user
     * @param accountId     the account UUID
     * @param filters       generated filter DTO from query parameters
     * @param pageable      pagination parameters
     * @return a page of {@link AccountApplicationRightView}
     * @throws io.github.linagora.linid.im.corelib.exception.ApiException with status {@code 404} when the account does
     *                                                                    not exist or the caller does not read its
     *                                                                    computed rights
     */
    Page<AccountApplicationRightView> findAllByAccountId(
        UserPrincipal userPrincipal,
        UUID accountId,
        AccountApplicationRightViewQueryFilterDto filters,
        Pageable pageable);

    /**
     * Retrieves the accounts with computed rights on an application, with these rights but without the claims.
     *
     * @param userPrincipal the authenticated user
     * @param applicationId the application UUID
     * @param filters       generated filter DTO from query parameters
     * @param roles         application roles, an account holding any of them matching; blank values are ignored, and
     *                      no value keeps every account
     * @param search        text to find in the external identifier, first name, last name or email, case ignored and
     *                      matched literally; a null or blank text keeps every account
     * @param pageable      pagination parameters
     * @return a page of {@link ApplicationAccountRightView}
     * @throws io.github.linagora.linid.im.corelib.exception.ApiException with status {@code 404} when the application
     *                                                                    does not exist or the caller does not read
     *                                                                    the computed rights on it
     */
    Page<ApplicationAccountRightView> findAllByApplicationId(
        UserPrincipal userPrincipal,
        UUID applicationId,
        ApplicationAccountRightViewQueryFilterDto filters,
        List<String> roles,
        String search,
        Pageable pageable);
}
