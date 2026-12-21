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

package io.github.linagora.linid.im.sync.service;

import io.github.linagora.linid.im.sync.model.recompute.RecomputeRightsDTO;
import io.github.linagora.linid.im.sync.model.recompute.RecomputeStatusDTO;
import java.util.UUID;

/**
 * Service interface for starting the jobs recomputing the rights, and for telling whether one runs or waits to run.
 */
public interface RecomputeJobService {

    /**
     * Starts the recomputation of the rights of an account in the background, unless one is already running for this
     * account, on any instance.
     *
     * @param accountId the identifier of the account, whose existence is checked by linid-api
     * @return whether a recomputation of the account was already running
     */
    RecomputeRightsDTO recomputeAccountRights(UUID accountId);

    /**
     * Starts the recomputation of the rights of all the accounts on an application in the background, unless one is
     * already running for this application, on any instance.
     *
     * @param applicationId the identifier of the application, which linid-api checks is deployed
     * @return whether a recomputation of the application was already running
     */
    RecomputeRightsDTO recomputeApplicationRights(UUID applicationId);

    /**
     * Tells whether a recomputation of the rights of an account runs or waits to run, on any instance.
     *
     * @param accountId the identifier of the account, whose existence is checked by linid-api
     * @return the status of the recomputation of the account
     */
    RecomputeStatusDTO getAccountRecomputeStatus(UUID accountId);

    /**
     * Tells whether a recomputation of the rights on an application runs or waits to run, on any instance.
     *
     * @param applicationId the identifier of the application, whose existence is checked by linid-api
     * @return the status of the recomputation of the application
     */
    RecomputeStatusDTO getApplicationRecomputeStatus(UUID applicationId);
}
