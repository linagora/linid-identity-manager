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

import io.github.linagora.linid.im.api.model.common.PeriodRecord;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import java.util.UUID;

/**
 * Request payload for the {@code PUT /lifecycles/suspend} endpoint, which suspends an account or an
 * organizational unit.
 *
 * @param accountId            identifier of the account to suspend, without {@code organizationalUnitId}
 * @param organizationalUnitId identifier of the organizational unit to suspend, without {@code accountId}
 * @param suspensionPeriod     time range during which the account or the organizational unit is suspended
 * @param reason               high-level reason code explaining the suspension
 * @param subreason            detailed classification of the suspension reason
 * @param comment              free-text comment about the suspension
 */
@Schema(description = "Request payload for suspending an account or an organizational unit")
public record LifecycleSuspensionRecord(
    @Schema(description = "Identifier of the account to suspend, without organizationalUnitId",
        example = "550e8400-e29b-41d4-a716-446655440000")
    UUID accountId,

    @Schema(description = "Identifier of the organizational unit to suspend, without accountId",
        example = "550e8400-e29b-41d4-a716-446655440000")
    UUID organizationalUnitId,

    @NotNull @Schema(description = "Time range during which the account or the organizational unit is suspended")
    PeriodRecord suspensionPeriod,

    @NotBlank @Schema(description = "High-level reason code", example = "DISCIPLINARY")
    String reason,

    @NotBlank @Schema(description = "Detailed classification of the suspension reason", example = "POLICY_VIOLATION")
    String subreason,

    @Schema(description = "Free-text comment", example = "Suspended pending investigation")
    String comment) implements LifecycleTarget {
}
