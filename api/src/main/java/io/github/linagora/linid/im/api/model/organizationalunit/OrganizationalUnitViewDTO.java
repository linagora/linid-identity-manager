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

package io.github.linagora.linid.im.api.model.organizationalunit;

import com.fasterxml.jackson.annotation.JsonProperty;
import io.github.linagora.linid.im.api.model.common.PeriodDTO;
import io.github.linagora.linid.im.api.persistence.model.OrganizationalUnitStatusEnum;
import io.swagger.v3.oas.annotations.media.Schema;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.time.OffsetDateTime;
import java.util.List;
import java.util.Map;
import java.util.UUID;

/**
 * Data Transfer Object representing an organizational unit in API responses.
 */
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
@Schema(description = "Organizational unit data transfer object")
public class OrganizationalUnitViewDTO {

    /**
     * Unique identifier of the organizational unit.
     */
    @Schema(description = "Unique identifier of the organizational unit",
        example = "550e8400-e29b-41d4-a716-446655440000")
    private UUID id;

    /**
     * Human-readable name of the organizational unit.
     */
    @Schema(description = "Human-readable name of the organizational unit", example = "Headquarters")
    private String name;

    /**
     * Type of the organizational unit.
     */
    @Schema(description = "Type of the organizational unit", example = "TEAM")
    private String type;

    /**
     * Identifier of the creator of this record.
     */
    @Schema(description = "Creator of the record", example = "John Doe")
    private String createdBy;

    /**
     * Identifier of the last updater of this record.
     */
    @Schema(description = "Last updater of the record", example = "John Doe")
    private String updatedBy;

    /**
     * Timestamp when the record was created.
     */
    @Schema(description = "Record creation date")
    private OffsetDateTime insertDate;

    /**
     * Timestamp when the record was last updated.
     */
    @Schema(description = "Record last update date")
    private OffsetDateTime updateDate;

    /**
     * Parent organizational units associated with the current organizational unit.
     *
     * <p>Represents the hierarchy path of the organizational unit.
     * Each entry describes a parent organizational unit linked to the current one.</p>
     */
    @Schema(description = "List of parent organizational units linked to the current organizational unit")
    private List<OrganizationalUnitRelationViewDTO> parents;

    /**
     * Identifier of the first parent organizational unit, in the order of {@link #parents}.
     *
     * <p>{@code null} for the root, and when the caller cannot read any of the parents.</p>
     */
    @Schema(
        description = "Identifier of the first parent organizational unit of the parents list. Null for the root, and "
            + "when the caller cannot read any of the parents",
        example = "550e8400-e29b-41d4-a716-446655440001",
        nullable = true
    )
    private UUID parentId;

    /**
     * Names of all parent organizational units associated with the current organizational unit.
     *
     * <p>When multiple parents are associated with the organizational unit, their names are represented as a
     * comma-separated list.
     */
    @Schema(
        description = "Comma-separated names of all parent organizational units associated with the current "
            + "organizational unit",
        example = "Headquarters, Research Department"
    )
    private String parentNames;

    /**
     * Comma-separated names of the distinct functional roles held by the accounts attached to the organizational
     * unit.
     */
    @Schema(
        description = "Comma-separated names of the distinct functional roles held by the accounts attached to the "
            + "organizational unit",
        example = "Manager, Member"
    )
    private String roleNames;

    /**
     * Every hierarchy path of the organizational unit, each one listing the identifiers of its ancestors from the
     * top-most ancestor (a unit without parent, normally the root) down to its parent. The paths are sorted by their
     * identifiers. A unit without parent, such as the root or the child of a deleted unit, gets a single empty path:
     * {@code [[]]}. A unit whose ancestors all loop, so that it reaches no unit without parent, gets no path:
     * {@code []}.
     */
    @Schema(
        description = "Every hierarchy path of the organizational unit. Each path lists the identifiers of its "
            + "ancestors from the top-most ancestor (a unit without parent, normally the root) down to its parent. "
            + "The paths are sorted by their identifiers. A unit without parent, such as the root or the child of a "
            + "deleted unit, gets a single empty path: [[]]. A unit whose ancestors all loop, so that it reaches no "
            + "unit without parent, gets no path: [].",
        example = "[[\"550e8400-e29b-41d4-a716-446655440002\", \"550e8400-e29b-41d4-a716-446655440001\"]]"
    )
    private List<List<UUID>> hierarchyPaths;

    /**
     * Time range during which the organizational unit is suspended.
     */
    @Schema(description = "Time range during which the organizational unit is suspended")
    private PeriodDTO suspensionPeriod;

    /**
     * High-level reason code explaining the suspension.
     */
    @Schema(description = "High-level suspension reason code", example = "REORGANIZATION")
    private String suspensionReason;

    /**
     * More detailed classification of the suspension reason.
     */
    @Schema(description = "Detailed classification of the suspension reason", example = "MERGER")
    private String suspensionSubreason;

    /**
     * Free-text comment providing additional context about the suspension.
     */
    @Schema(description = "Free-text suspension comment", example = "Suspended pending department merger")
    private String suspensionComment;

    /**
     * Free-text comment providing additional context about the reactivation.
     */
    @Schema(description = "Free-text reactivation comment", example = "Reactivated after merger completion")
    private String reactivationComment;

    /**
     * Whether the organizational unit is currently suspended (the current instant falls within the
     * suspension period, including open-ended suspensions).
     */
    @JsonProperty("isSuspended")
    @Schema(description = "Whether the organizational unit is currently suspended", example = "false")
    private boolean suspended;

    /**
     * Computed organizational unit status (ACTIVE or SUSPENDED).
     */
    @Schema(description = "Computed organizational unit status", example = "ACTIVE")
    private OrganizationalUnitStatusEnum status;

    /**
     * Additional deployment-specific attributes stored as JSON.
     */
    @Schema(description = "Additional deployment-specific attributes stored as JSON")
    private Map<String, Object> extraParameters;
}
