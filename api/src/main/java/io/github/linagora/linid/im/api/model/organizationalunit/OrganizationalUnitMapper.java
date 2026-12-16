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

import io.github.linagora.linid.im.api.model.common.CommonMapper;
import io.github.linagora.linid.im.api.model.user.UserPrincipal;
import io.github.linagora.linid.im.api.persistence.model.OrganizationalUnit;
import io.github.linagora.linid.im.api.persistence.model.OrganizationalUnitDistinctView;
import io.github.linagora.linid.im.api.persistence.model.OrganizationalUnitView;
import java.util.List;
import java.util.UUID;
import org.mapstruct.Mapper;
import org.mapstruct.Mapping;

/**
 * MapStruct mapper responsible for converting between
 * {@link OrganizationalUnit} entities and their associated DTO/record models.
 */
@Mapper(componentModel = "spring", uses = CommonMapper.class)
public interface OrganizationalUnitMapper {

    /**
     * Creates an {@link OrganizationalUnit} entity from an
     * {@link OrganizationalUnitRecord}.
     * <p>Audit fields and technical metadata are automatically initialized or ignored
     * during the mapping process.
     *
     * @param organizationalUnitRecord the source organizational unit record
     * @param userPrincipal            the authenticated user used to populate audit fields
     * @return the mapped organizational unit entity
     */
    @Mapping(target = "id", ignore = true)
    @Mapping(target = "insertDate", ignore = true)
    @Mapping(target = "updateDate", ignore = true)
    @Mapping(target = "createdBy", source = "userPrincipal.id")
    @Mapping(target = "updatedBy", source = "userPrincipal.id")
    @Mapping(target = "extraParameters", source = "organizationalUnitRecord.extraParameters",
        defaultExpression = "java(new java.util.HashMap<>())")
    OrganizationalUnit toEntity(OrganizationalUnitRecord organizationalUnitRecord, UserPrincipal userPrincipal);

    /**
     * Converts an {@link OrganizationalUnit} entity into an
     * {@link OrganizationalUnitDTO}.
     *
     * @param organizationalUnit the source entity
     * @return the mapped DTO
     */
    OrganizationalUnitDTO toDTO(OrganizationalUnit organizationalUnit);

    /**
     * Converts an {@link OrganizationalUnitView} entity into an
     * {@link OrganizationalUnitViewDTO}.
     *
     * <p>The suspension fields are mapped flat onto the DTO (mirroring
     * {@link io.github.linagora.linid.im.api.model.account.AccountViewDTO}); the
     * {@code suspensionPeriod} range is converted to a
     * {@link io.github.linagora.linid.im.api.model.common.PeriodDTO} via {@link CommonMapper}.</p>
     *
     * @param organizationalUnit the source entity
     * @return the mapped DTO
     */
    @Mapping(target = "parentId", source = "parents")
    OrganizationalUnitViewDTO toDTO(OrganizationalUnitView organizationalUnit);

    /**
     * Converts an {@link OrganizationalUnitDistinctView} entity into an
     * {@link OrganizationalUnitViewDTO}.
     *
     * <p>The suspension fields are mapped flat onto the DTO (mirroring
     * {@link io.github.linagora.linid.im.api.model.account.AccountViewDTO}); the
     * {@code suspensionPeriod} range is converted to a
     * {@link io.github.linagora.linid.im.api.model.common.PeriodDTO} via {@link CommonMapper}.</p>
     *
     * @param organizationalUnit the source entity
     * @return the mapped DTO
     */
    @Mapping(target = "parentId", source = "parents")
    OrganizationalUnitViewDTO toDTO(OrganizationalUnitDistinctView organizationalUnit);

    /**
     * Returns the identifier of the first parent of an organizational unit.
     *
     * @param parents the parents of the organizational unit, possibly {@code null}
     * @return the identifier of the first parent, or {@code null} without parent
     */
    default UUID firstParentId(final List<OrganizationalUnitRelationViewDTO> parents) {
        if (parents == null || parents.isEmpty()) {
            return null;
        }
        return parents.getFirst().getParent();
    }
}
