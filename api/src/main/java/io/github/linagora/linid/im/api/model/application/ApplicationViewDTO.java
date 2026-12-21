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

import io.swagger.v3.oas.annotations.media.Schema;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

/**
 * Data Transfer Object representing an enriched application read from the {@code applications_view}.
 *
 * <p>The {@code createdBy} and {@code updatedBy} fields hold the full name of the referenced account
 * rather than its identifier.</p>
 */
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
@Schema(description = "Application view data transfer object")
public class ApplicationViewDTO {

    /**
     * Unique identifier of the application.
     */
    @Schema(description = "Unique identifier of the application", example = "550e8400-e29b-41d4-a716-446655440000")
    private UUID id;

    /**
     * Functional unique identifier of the application.
     */
    @Schema(description = "Functional unique identifier of the application", example = "my-app")
    private String code;

    /**
     * Human-readable name of the application.
     */
    @Schema(description = "Human-readable name of the application", example = "My Application")
    private String name;

    /**
     * Free-text description of the application.
     */
    @Schema(description = "Free-text description of the application", example = "Internal HR application")
    private String description;

    /**
     * Type of the application.
     */
    @Schema(description = "Type of the application", example = "OIDC")
    private String type;

    /**
     * Standard OpenID Connect scopes of the application, in the standard order (openid, profile, email, address,
     * phone). Each scope adds its standard claims; {@code openid} is always present.
     */
    @Schema(description = "Standard OpenID Connect scopes of the application, in the standard order (openid, profile, "
        + "email, address, phone). Each scope adds its standard claims; openid is always present",
        example = "[\"openid\", \"email\"]")
    private List<String> scopes;

    /**
     * Template of the specific claims of the application, rendered after the claims of the scopes.
     */
    @Schema(description = "Template of the specific claims of the application, rendered after the claims of the "
        + "scopes, whose keys it can override")
    private String claimsTemplate;

    /**
     * Date and time when the application script was deployed on OPA.
     */
    @Schema(description = "Date and time when the application script was deployed on OPA",
        example = "2026-06-29T10:15:30+00:00")
    private OffsetDateTime deployedAt;

    /**
     * JSON configuration of the application.
     */
    @Schema(description = "JSON configuration of the application", example = "{ \"timeout\": 30 }")
    private String configuration;

    /**
     * Optional domain associated with the application.
     */
    @Schema(description = "Domain associated with the application", example = "Security")
    private String domain;

    /**
     * Full name of the creator of this record.
     */
    @Schema(description = "Full name of the record creator", example = "John Doe")
    private String createdBy;

    /**
     * Indicates whether an OPA Rego policy script is defined for the application.
     */
    @Schema(description = "Indicates whether an OPA Rego policy script is defined for the application",
        example = "true")
    private Boolean hasScript;

    /**
     * Full name of the last updater of this record.
     */
    @Schema(description = "Full name of the record last updater", example = "John Doe")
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
     * Additional deployment-specific attributes stored as JSON.
     */
    @Schema(description = "Additional deployment-specific attributes stored as JSON")
    private Map<String, Object> extraParameters;
}
