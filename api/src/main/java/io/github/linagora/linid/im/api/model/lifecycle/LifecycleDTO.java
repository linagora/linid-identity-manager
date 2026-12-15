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

package io.github.linagora.linid.im.api.model.lifecycle;

import io.github.linagora.linid.im.api.model.common.PeriodDTO;
import io.swagger.v3.oas.annotations.media.Schema;
import java.time.OffsetDateTime;
import java.util.UUID;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

/**
 * Data Transfer Object representing the lifecycle of an account or of an organizational unit in API
 * responses.
 *
 * <p>Exactly one of {@code accountId} and {@code organizationalUnitId} is set. The validity period, the
 * activation timestamp and the deactivation fields only apply to an account and are {@code null} for an
 * organizational unit. The computed status is not part of the lifecycle: it is read on the account or on
 * the organizational unit.</p>
 */
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
@Schema(description = "Lifecycle of an account or of an organizational unit")
public class LifecycleDTO {

    /**
     * Unique identifier of the lifecycle.
     */
    @Schema(description = "Unique identifier of the lifecycle", example = "550e8400-e29b-41d4-a716-446655440000")
    private UUID id;

    /**
     * Identifier of the account; {@code null} for the lifecycle of an organizational unit.
     */
    @Schema(description = "Identifier of the account; null for the lifecycle of an organizational unit",
        example = "550e8400-e29b-41d4-a716-446655440000")
    private UUID accountId;

    /**
     * Identifier of the organizational unit; {@code null} for the lifecycle of an account.
     */
    @Schema(description = "Identifier of the organizational unit; null for the lifecycle of an account",
        example = "550e8400-e29b-41d4-a716-446655440000")
    private UUID organizationalUnitId;

    /**
     * Account only: time range during which the account is considered valid.
     */
    @Schema(description = "Account only: time range during which the account is considered valid")
    private PeriodDTO validityPeriod;

    /**
     * Time range during which the account or the organizational unit is suspended.
     */
    @Schema(description = "Time range during which the account or the organizational unit is suspended")
    private PeriodDTO suspensionPeriod;

    /**
     * Account only: timestamp when the account was activated.
     */
    @Schema(description = "Account only: timestamp when the account was activated",
        example = "2025-02-01T00:00:00Z")
    private OffsetDateTime activationAt;

    /**
     * High-level reason code explaining the suspension.
     */
    @Schema(description = "High-level reason code explaining the suspension", example = "DISCIPLINARY")
    private String suspensionReason;

    /**
     * Detailed classification of the suspension reason.
     */
    @Schema(description = "Detailed classification of the suspension reason", example = "POLICY_VIOLATION")
    private String suspensionSubreason;

    /**
     * Free-text comment about the suspension.
     */
    @Schema(description = "Free-text comment about the suspension", example = "Suspended pending investigation")
    private String suspensionComment;

    /**
     * Account only: high-level reason code explaining the deactivation.
     */
    @Schema(description = "Account only: high-level reason code explaining the deactivation", example = "OFFBOARDING")
    private String deactivationReason;

    /**
     * Account only: detailed classification of the deactivation reason.
     */
    @Schema(description = "Account only: detailed classification of the deactivation reason",
        example = "CONTRACT_END")
    private String deactivationSubreason;

    /**
     * Account only: free-text comment about the deactivation.
     */
    @Schema(description = "Account only: free-text comment about the deactivation",
        example = "Deactivated after contract termination")
    private String deactivationComment;

    /**
     * Free-text comment about the last reactivation.
     */
    @Schema(description = "Free-text comment about the last reactivation", example = "Investigation closed")
    private String reactivationComment;

    /**
     * Identifier of the creator of the lifecycle.
     */
    @Schema(description = "Identifier of the creator of the lifecycle")
    private UUID createdBy;

    /**
     * Identifier of the last updater of the lifecycle.
     */
    @Schema(description = "Identifier of the last updater of the lifecycle")
    private UUID updatedBy;

    /**
     * Creation date of the lifecycle.
     */
    @Schema(description = "Creation date of the lifecycle", example = "2025-01-01T00:00:00Z")
    private OffsetDateTime insertDate;

    /**
     * Last update date of the lifecycle.
     */
    @Schema(description = "Last update date of the lifecycle", example = "2025-01-01T00:00:00Z")
    private OffsetDateTime updateDate;
}
