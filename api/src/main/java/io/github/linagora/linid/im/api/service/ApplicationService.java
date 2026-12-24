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

import io.github.linagora.linid.im.api.model.application.ApplicationRecord;
import io.github.linagora.linid.im.api.model.user.UserPrincipal;
import io.github.linagora.linid.im.api.persistence.model.Application;
import io.github.linagora.linid.im.api.persistence.model.ApplicationView;
import io.github.linagora.linid.im.api.persistence.model.ApplicationViewQueryFilterDto;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;

import java.util.UUID;

/**
 * Service interface for application management operations.
 */
public interface ApplicationService {

    /**
     * Creates a new application from the given request.
     *
     * <p>The {@code code} must be unique. Absent {@code scopes} give {@code ["openid"]}, and an absent or blank
     * {@code claimsTemplate} gives {@code {}}; the scopes must be standard OpenID Connect scopes, without duplicate,
     * and {@code openid} is added when they omit it. The {@code claimsTemplateChecksum} is computed from the
     * {@code scopes} and the {@code claimsTemplate}. The {@code script}, its {@code scriptChecksum}, the
     * {@code deployedAt} date and the {@code configuration} are managed by a separate process and are therefore never
     * set from the creation request.</p>
     *
     * @param userPrincipal the authenticated user
     * @param application   the application creation record
     * @return the created application entity
     */
    Application create(UserPrincipal userPrincipal, ApplicationRecord application);

    /**
     * Retrieves a paginated list of applications, optionally filtered.
     *
     * @param userPrincipal the authenticated user
     * @param filters       generated filter DTO from query parameters
     * @param pageable      pagination information
     * @return a page of application views
     */
    Page<ApplicationView> findAll(UserPrincipal userPrincipal, ApplicationViewQueryFilterDto filters,
                                  Pageable pageable);

    /**
     * Retrieves an application entity by its unique identifier.
     *
     * @param userPrincipal the authenticated user
     * @param id            the application UUID
     * @return the application entity
     */
    Application findById(UserPrincipal userPrincipal, UUID id);

    /**
     * Checks whether an application exists for the given identifier.
     *
     * @param userPrincipal the authenticated user
     * @param id            the application UUID
     */
    void existsById(UserPrincipal userPrincipal, UUID id);

    /**
     * Checks that the caller can change the application, before an operation that the database cannot refuse itself,
     * such as a recomputation of its rights by sync-api.
     *
     * @param userPrincipal the authenticated user
     * @param id            the application UUID
     * @throws io.github.linagora.linid.im.corelib.exception.ApiException with status {@code 404} when the caller cannot
     *     read the application, and {@code 403} when they cannot change it
     */
    void ensureChangeable(UserPrincipal userPrincipal, UUID id);

    /**
     * Retrieves an application view by its unique identifier.
     *
     * @param userPrincipal the authenticated user
     * @param id            the application UUID
     * @return the application view entity
     */
    ApplicationView findViewById(UserPrincipal userPrincipal, UUID id);

    /**
     * Updates the application with the given identifier.
     *
     * <p>The {@code claimsTemplateChecksum} is computed from the {@code scopes} and the {@code claimsTemplate}
     * and updated when it differs from the stored one. The {@code script}, its {@code scriptChecksum}, the
     * {@code deployedAt} date and the {@code configuration} are left untouched, as they are managed by a separate
     * process.</p>
     *
     * <p>The system-reserved application is immutable: updating it is rejected with an HTTP 400.</p>
     *
     * <p>The {@code scopes}, the {@code claimsTemplate} and the {@code extraParameters} are only replaced when
     * provided in the record; the stored value is kept otherwise. Provided scopes are checked as on creation, and a
     * blank claims template is stored as {@code {}}.</p>
     *
     * @param userPrincipal the authenticated user
     * @param id            the application UUID
     * @param application   the update record
     * @return the updated application entity
     */
    Application update(UserPrincipal userPrincipal, UUID id, ApplicationRecord application);

    /**
     * Deletes an application by its unique identifier.
     *
     * <p>The system-reserved application is immutable: deleting it is rejected with an HTTP 400.</p>
     *
     * @param userPrincipal the authenticated user
     * @param id            the application UUID
     */
    void deleteById(UserPrincipal userPrincipal, UUID id);

    /**
     * Regenerates and stores the OPA policy of the application with the given identifier.
     *
     * <p>Retrieves the active rules of the application, generates the policy script, computes its checksum, stores both
     * on the application entity and resets the deployment status by setting {@code deployedAt} to {@code null} so the
     * application is picked up by the next scheduled deployment.</p>
     *
     * @param userPrincipal the authenticated user whose change of the rules requires the regeneration
     * @param applicationId the identifier of the application whose policy must be regenerated
     */
    void regeneratePolicy(UserPrincipal userPrincipal, UUID applicationId);
}
