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
import io.hypersistence.utils.hibernate.type.range.PostgreSQLRangeType;
import io.hypersistence.utils.hibernate.type.range.Range;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.OffsetDateTime;
import java.time.ZonedDateTime;
import java.util.Date;
import java.util.UUID;
import lombok.AllArgsConstructor;
import lombok.Data;
import lombok.EqualsAndHashCode;
import lombok.NoArgsConstructor;
import lombok.experimental.SuperBuilder;
import org.hibernate.annotations.DynamicInsert;
import org.hibernate.annotations.Type;

/**
 * JPA entity representing the lifecycle of an account or of an organizational unit.
 *
 * <p>Maps to the {@code lifecycles} table. Each row belongs to exactly one {@link Account} or one
 * {@link OrganizationalUnit}: exactly one of {@code act_id} and {@code oun_id} is set, as enforced by
 * the {@code ck_lifecycles_one_resource} constraint, and each of them is unique. The lifecycle of an
 * account is created by the API with the account; that of an organizational unit is created by a
 * database trigger whenever the unit is inserted. The validity period, the activation timestamp and
 * the deactivation fields only apply to an account and stay {@code null} for an organizational unit.
 * Inherits audit fields from {@link AbstractEntity}.</p>
 */
@Entity
@Table(name = "lifecycles")
@DynamicInsert
@Data
@SuperBuilder
@NoArgsConstructor
@AllArgsConstructor
@EqualsAndHashCode(callSuper = true)
public class Lifecycle extends AbstractEntity {

    /**
     * Unique identifier of the lifecycle record, auto-generated as UUID.
     */
    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    @Column(name = "lfc_id")
    @FilterType(type = UUID.class)
    private UUID id;

    /**
     * Identifier of the owning account. {@code null} for the lifecycle of an organizational unit.
     */
    @Column(name = "act_id")
    @FilterType(type = UUID.class)
    private UUID accountId;

    /**
     * Identifier of the owning organizational unit. {@code null} for the lifecycle of an account.
     */
    @Column(name = "oun_id")
    @FilterType(type = UUID.class)
    private UUID organizationalUnitId;

    /**
     * Time range during which the account is considered valid. Stored as {@code TSTZRANGE}.
     * Given at the creation of an account; {@code null} for an organizational unit.
     */
    @Type(PostgreSQLRangeType.class)
    @Column(name = "validity_period", columnDefinition = "tstzrange")
    private Range<ZonedDateTime> validityPeriod;

    /**
     * Time range during which the account or the organizational unit is suspended. Stored as
     * {@code TSTZRANGE}. {@code null} when no suspension is configured.
     */
    @Type(PostgreSQLRangeType.class)
    @Column(name = "suspension_period", columnDefinition = "tstzrange")
    private Range<ZonedDateTime> suspensionPeriod;

    /**
     * Timestamp when the account was activated or reactivated.
     * {@code null} until the account is activated, and for an organizational unit.
     */
    @Column(name = "activation_at")
    @FilterType(type = Date.class)
    private OffsetDateTime activationAt;

    /**
     * High-level reason code explaining a suspension. {@code null} when the account or the organizational unit is
     * not suspended and no suspension is scheduled.
     */
    @Column(name = "suspension_reason")
    @FilterType(type = String.class)
    private String suspensionReason;

    /**
     * More detailed classification of the suspension reason. {@code null} when the account or the organizational
     * unit is not suspended and no suspension is scheduled.
     */
    @Column(name = "suspension_subreason")
    @FilterType(type = String.class)
    private String suspensionSubreason;

    /**
     * Free-text comment providing additional context about a suspension. {@code null} when not provided.
     */
    @Column(name = "suspension_comment")
    @FilterType(type = String.class)
    private String suspensionComment;

    /**
     * High-level reason code explaining a deactivation. {@code null} when the account is not deactivated and no
     * deactivation is scheduled.
     */
    @Column(name = "deactivation_reason")
    @FilterType(type = String.class)
    private String deactivationReason;

    /**
     * More detailed classification of the deactivation reason. {@code null} when the account is not deactivated and no
     * deactivation is scheduled.
     */
    @Column(name = "deactivation_subreason")
    @FilterType(type = String.class)
    private String deactivationSubreason;

    /**
     * Free-text comment providing additional context about a deactivation. {@code null} when not provided.
     */
    @Column(name = "deactivation_comment")
    @FilterType(type = String.class)
    private String deactivationComment;

    /**
     * Free-text comment providing additional context about a reactivation. {@code null} when the account or the
     * organizational unit has never been reactivated.
     */
    @Column(name = "reactivation_comment")
    @FilterType(type = String.class)
    private String reactivationComment;
}
