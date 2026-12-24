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

import io.swagger.v3.oas.annotations.media.ArraySchema;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;

import java.util.List;
import java.util.Map;

/**
 * Request payload for creating or updating an application.
 *
 * <p>The {@code roles} are intentionally omitted: they are managed as a sub-resource, through the
 * {@code /applications/{applicationId}/roles} endpoints. The {@code claimsTemplateChecksum} is computed from
 * the {@code scopes} and the {@code claimsTemplate} by the service and is therefore not part of the request. The
 * {@code script}, its {@code scriptChecksum}, the {@code deployedAt} date and the {@code configuration} are managed
 * by a separate process and are therefore not part of the request.</p>
 *
 * @param code           functional unique identifier of the application
 * @param name           human-readable name of the application
 * @param description     optional free-text description of the application
 * @param type           type of the application
 * @param scopes         standard OpenID Connect scopes of the application, each adding its standard claims, stored
 *                       in the standard order whatever their order, with {@code openid} even when omitted;
 *                       {@code ["openid"]} on creation and the stored scopes on update when {@code null}
 * @param claimsTemplate template of the specific claims of the application, rendered after the claims of the
 *                       scopes; {@code {}} when blank, on creation when {@code null}, and the stored template on
 *                       update when {@code null}
 * @param domain         optional domain associated with the application
 * @param extraParameters additional deployment-specific attributes stored as JSON.
 */
@Schema(description = "Request payload for creating or updating an application")
public record ApplicationRecord(
    @NotBlank
    @Pattern(regexp = "^[a-zA-Z-_0-9]+$")
    @Schema(description = "Functional unique identifier of the application", example = "my-app")
    String code,

    @NotBlank @Schema(description = "Human-readable name of the application", example = "My Application")
    String name,

    @Schema(description = "Free-text description of the application", example = "Internal HR application")
    String description,

    @NotBlank @Schema(description = "Type of the application", example = "OIDC")
    String type,

    @ArraySchema(
        arraySchema = @Schema(description = "Standard OpenID Connect scopes of the application (openid, profile, "
            + "email, address, phone), each adding its standard claims, stored in this order whatever the order "
            + "given. openid is always stored, even when omitted from the list. Defaults to "
            + "[\"openid\"] on creation; the stored scopes are kept when omitted on update",
            example = "[\"openid\", \"email\"]"),
        schema = @Schema(allowableValues = {"openid", "profile", "email", "address", "phone"}))
    List<String> scopes,

    @Schema(description = "Template of the specific claims of the application, rendered after the claims of the "
        + "scopes, whose keys it can override. Stored as {} when blank, or when omitted on creation; the stored "
        + "template is kept when omitted on update",
        example = "{ \"roles\": {{ roles | tojson }} }")
    String claimsTemplate,

    @Schema(description = "Optional domain associated with the application", example = "Security")
    String domain,

    @Schema(description = "Additional deployment-specific attributes stored as JSON")
    Map<String, Object> extraParameters
) {
}
