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

package io.github.linagora.linid.im.api.persistence.model;

import io.github.zorin95670.predicate.FilterType;
import io.github.zorin95670.processor.annotation.QueryFilter;
import io.github.zorin95670.processor.annotation.QueryFilterField;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;
import org.hibernate.annotations.Immutable;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.type.SqlTypes;

/**
 * Read-only entity mapped to {@code application_account_rights_view}: the rights computed by sync-api for an account
 * on an application, with the identity and status of the account and whether the rights are outdated.
 */
@Entity
@Table(name = "application_account_rights_view")
@Data
@Immutable
@Builder
@NoArgsConstructor
@AllArgsConstructor
@QueryFilter
public class ApplicationAccountRightView {

    /**
     * Identifier of the computed rights row (UUID).
     */
    @Id
    @Column(name = "cpr_id")
    private UUID id;

    /**
     * Identifier of the application (UUID).
     */
    @Column(name = "app_id")
    @FilterType(type = UUID.class)
    @QueryFilterField(type = UUID.class, description = "Application identifier")
    private UUID applicationId;

    /**
     * Identifier of the account (UUID).
     */
    @Column(name = "act_id")
    private UUID accountId;

    /**
     * External identifier of the account.
     */
    @Column(name = "external_id")
    private String externalId;

    /**
     * First name of the account holder.
     */
    @Column(name = "firstname")
    private String firstname;

    /**
     * Last name of the account holder.
     */
    @Column(name = "lastname")
    private String lastname;

    /**
     * Email address of the account.
     */
    @Column(name = "email")
    private String email;

    /**
     * Computed lifecycle status of the account.
     */
    @Enumerated(EnumType.STRING)
    @Column(name = "status")
    @FilterType(type = String.class)
    @QueryFilterField(type = String.class, description = "Computed account status (ACTIVE, SUSPENDED or INACTIVE)")
    private AccountStatusEnum status;

    /**
     * Whether OPA allows the account on the application.
     */
    @Column(name = "allow")
    @FilterType(type = Boolean.class)
    @QueryFilterField(type = Boolean.class, description = "Whether the account can access the application")
    private Boolean allow;

    /**
     * Application roles returned by OPA for the account.
     */
    @Column(name = "roles", columnDefinition = "jsonb")
    @JdbcTypeCode(SqlTypes.JSON)
    private List<String> roles;

    /**
     * Date and time of the last successful computation.
     */
    @Column(name = "computed_at")
    private OffsetDateTime computedAt;

    /**
     * Whether the payload of the account, the script, the scopes or the claims template of the application changed
     * since the last successful computation.
     */
    @Column(name = "outdated")
    @FilterType(type = Boolean.class)
    @QueryFilterField(type = Boolean.class,
        description = "Whether the rights wait for a recomputation (true) or are up to date (false)")
    private Boolean outdated;
}
