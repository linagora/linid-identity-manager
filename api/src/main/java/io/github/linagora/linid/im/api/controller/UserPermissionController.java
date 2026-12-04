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

package io.github.linagora.linid.im.api.controller;

import io.github.linagora.linid.im.api.model.user.UserPermissionsDTO;
import io.github.linagora.linid.im.api.model.user.UserPrincipal;
import io.github.linagora.linid.im.api.service.UserPermissionService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.responses.ApiResponse;
import io.swagger.v3.oas.annotations.tags.Tag;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * REST controller for the permissions of the authenticated user.
 *
 * <p>Tells the front which tabs and actions to show. The user is always resolved from the security context
 * ({@code @AuthenticationPrincipal}): a caller only gets their own permissions, even when they can read those of other
 * accounts.</p>
 */
@Slf4j
@RestController
@RequiredArgsConstructor
@Tag(name = "User permissions", description = "Permissions of the authenticated user")
public class UserPermissionController {

    /**
     * Service computing the permissions of the authenticated user.
     */
    private final UserPermissionService userPermissionService;

    /**
     * Retrieves the permissions of the authenticated user.
     *
     * @param userPrincipal the authenticated user
     * @return the permissions of the user with HTTP 200 status, with empty lists when they have none
     */
    @GetMapping("/me/permissions")
    @Operation(summary = "Get the permissions of the authenticated user",
        description = "Returns the identifier of the account of the caller, whether they are the SUPER_ADMIN, their "
            + "global roles, and the organizational units, groups and applications they manage, inherited ones "
            + "included: the child units of a managed unit, the child groups of a managed group, the groups of the "
            + "managed units with their child groups. Each identifier appears once. Only the permissions of the "
            + "caller are returned, without pagination.")
    @ApiResponse(responseCode = "200",
        description = "Permissions of the authenticated user, with empty lists when they have none")
    public ResponseEntity<UserPermissionsDTO> findMine(@AuthenticationPrincipal final UserPrincipal userPrincipal) {
        log.info("[{}] Received GET request for the permissions of the current user", userPrincipal.getEmail());
        return ResponseEntity.ok(userPermissionService.findByUser(userPrincipal));
    }
}
