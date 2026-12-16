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

package io.github.linagora.linid.im.api.model.user;

import io.swagger.v3.oas.annotations.media.Schema;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

/**
 * Permissions of the authenticated user, which tell the front which tabs and actions to show.
 *
 * <p>The organizational units and groups include the inherited ones: the child units of a managed unit, the child
 * groups of a managed group, and the groups of the managed units with their child groups. Each identifier appears
 * once. The lists are never {@code null}: a user without any permission gets empty lists.</p>
 */
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
@Schema(description = "Permissions of the authenticated user, inherited ones included")
public class UserPermissionsDTO {

    /**
     * Identifier of the account of the user.
     */
    @Schema(description = "Identifier of the account of the user", example = "550e8400-e29b-41d4-a716-446655440000")
    private UUID accountId;

    /**
     * Whether the user is the SUPER_ADMIN declared by {@code LINID_SUPER_ADMIN_SUB}.
     */
    @Schema(description = "True when the user is the SUPER_ADMIN declared by LINID_SUPER_ADMIN_SUB", example = "false")
    private boolean superAdmin;

    /**
     * Global roles held by the user.
     */
    @Builder.Default
    @Schema(description = "Global roles held by the user")
    private List<String> globalRoles = new ArrayList<>();

    /**
     * Identifiers of the organizational units managed by the user, with their child units.
     */
    @Builder.Default
    @Schema(description = "Identifiers of the organizational units managed by the user, with their child units")
    private List<UUID> organizationalUnitIds = new ArrayList<>();

    /**
     * Identifiers of the groups managed by the user, directly or through a managed organizational unit, with their
     * child groups.
     */
    @Builder.Default
    @Schema(description = "Identifiers of the groups managed by the user, directly or through a managed "
        + "organizational unit, with their child groups")
    private List<UUID> groupIds = new ArrayList<>();

    /**
     * Identifiers of the applications managed by the user.
     */
    @Builder.Default
    @Schema(description = "Identifiers of the applications managed by the user")
    private List<UUID> applicationIds = new ArrayList<>();
}
