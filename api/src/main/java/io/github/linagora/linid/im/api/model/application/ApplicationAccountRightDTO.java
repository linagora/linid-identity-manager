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

package io.github.linagora.linid.im.api.model.application;

import io.github.linagora.linid.im.api.persistence.model.AccountStatusEnum;
import io.swagger.v3.oas.annotations.media.Schema;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

/**
 * Rights computed by sync-api for an account on an application, with the identity of the account, without the claims.
 */
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
@Schema(description = "Account with rights computed on an application, without the claims")
public class ApplicationAccountRightDTO {

    /**
     * Identifier of the account.
     */
    @Schema(description = "Identifier of the account", example = "a1b2c3d4-e5f6-4a7b-8c9d-0e1f2a3b4c5d")
    private UUID accountId;

    /**
     * External identifier of the account.
     */
    @Schema(description = "External identifier of the account", example = "jdupont")
    private String externalId;

    /**
     * First name of the account holder.
     */
    @Schema(description = "First name of the account holder", example = "Jeanne")
    private String firstname;

    /**
     * Last name of the account holder.
     */
    @Schema(description = "Last name of the account holder", example = "Dupont")
    private String lastname;

    /**
     * Email address of the account.
     */
    @Schema(description = "Email address of the account", example = "jdupont@example.com")
    private String email;

    /**
     * Computed lifecycle status of the account.
     */
    @Schema(description = "Computed lifecycle status of the account", example = "ACTIVE")
    private AccountStatusEnum status;

    /**
     * Whether the account can access the application.
     */
    @Schema(description = "Whether the account can access the application (allow returned by OPA)", example = "true")
    private Boolean allow;

    /**
     * Application roles of the account.
     */
    @Schema(description = "Application roles of the account returned by OPA",
        example = "[\"developer\", \"maintainer\"]")
    private List<String> roles;

    /**
     * Date and time of the last successful computation.
     */
    @Schema(description = "Date and time of the last successful computation", example = "2026-12-16T02:00:41Z")
    private OffsetDateTime computedAt;

    /**
     * Whether the rights wait for a recomputation.
     */
    @Schema(description = "True when the payload of the account, the script, the scopes or the claims template of "
        + "the application changed since the computation: the rights are those of the previous version until the "
        + "next cycle or a recomputation", example = "false")
    private Boolean outdated;
}
