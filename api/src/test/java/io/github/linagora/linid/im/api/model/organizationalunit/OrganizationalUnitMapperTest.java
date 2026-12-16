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

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

import io.github.linagora.linid.im.api.model.common.CommonMapper;
import io.github.linagora.linid.im.api.model.user.UserPrincipal;
import io.github.linagora.linid.im.api.persistence.model.OrganizationalUnitDistinctView;
import io.github.linagora.linid.im.api.persistence.model.OrganizationalUnitStatusEnum;
import io.github.linagora.linid.im.api.persistence.model.OrganizationalUnitView;
import io.hypersistence.utils.hibernate.type.range.Range;
import java.lang.reflect.Field;
import java.time.ZonedDateTime;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

@DisplayName("Test class: OrganizationalUnitMapper")
class OrganizationalUnitMapperTest {

    private OrganizationalUnitMapper mapper;

    @BeforeEach
    void setUp() throws ReflectiveOperationException {
        OrganizationalUnitMapperImpl impl = new OrganizationalUnitMapperImpl();
        Field commonMapperField = OrganizationalUnitMapperImpl.class.getDeclaredField("commonMapper");
        commonMapperField.setAccessible(true);
        commonMapperField.set(impl, new CommonMapper());
        mapper = impl;
    }

    @Test
    @DisplayName("toDTO should map the flat suspension fields when a suspension is configured")
    void testToDTO_shouldMapSuspendedStatus() {
        ZonedDateTime start = ZonedDateTime.now().minusDays(1);
        ZonedDateTime end = ZonedDateTime.now().plusDays(10);
        OrganizationalUnitView view = new OrganizationalUnitView();
        view.setId(UUID.randomUUID());
        view.setName("Finance");
        view.setType("DEPARTMENT");
        view.setSuspensionPeriod(Range.closedOpen(start, end));
        view.setSuspensionReason("REORGANIZATION");
        view.setSuspensionSubreason("MERGER");
        view.setSuspensionComment("pending merger");
        view.setSuspended(true);
        view.setStatus(OrganizationalUnitStatusEnum.SUSPENDED);

        OrganizationalUnitViewDTO dto = mapper.toDTO(view);

        assertEquals("Finance", dto.getName());
        assertEquals("DEPARTMENT", dto.getType());
        assertNotNull(dto.getSuspensionPeriod());
        assertEquals("REORGANIZATION", dto.getSuspensionReason());
        assertEquals("MERGER", dto.getSuspensionSubreason());
        assertEquals("pending merger", dto.getSuspensionComment());
        assertTrue(dto.isSuspended());
        assertEquals(OrganizationalUnitStatusEnum.SUSPENDED, dto.getStatus());
    }

    @Test
    @DisplayName("toDTO should expose no suspension when none is configured")
    void testToDTO_shouldMapEmptyStatus() {
        OrganizationalUnitView view = new OrganizationalUnitView();
        view.setId(UUID.randomUUID());
        view.setName("HR");
        view.setType("DEPARTMENT");
        view.setSuspensionPeriod(null);
        view.setSuspended(false);
        view.setStatus(OrganizationalUnitStatusEnum.ACTIVE);

        OrganizationalUnitViewDTO dto = mapper.toDTO(view);

        assertNull(dto.getSuspensionPeriod());
        assertNull(dto.getSuspensionReason());
        assertFalse(dto.isSuspended());
        assertEquals(OrganizationalUnitStatusEnum.ACTIVE, dto.getStatus());
    }

    @Test
    @DisplayName("toDTO should expose no parentId when the organizational unit has no parent")
    void testToDTO_shouldMapNullParentIdWithoutParent() {
        OrganizationalUnitView view = new OrganizationalUnitView();
        OrganizationalUnitDistinctView distinctView = new OrganizationalUnitDistinctView();

        assertNull(mapper.toDTO(view).getParentId());
        assertNull(mapper.toDTO(distinctView).getParentId());

        view.setParents(List.of());
        distinctView.setParents(List.of());

        assertNull(mapper.toDTO(view).getParentId());
        assertNull(mapper.toDTO(distinctView).getParentId());
    }

    @Test
    @DisplayName("toDTO should expose the identifier of the parent when the organizational unit has one parent")
    void testToDTO_shouldMapParentIdWithOneParent() {
        OrganizationalUnitRelationViewDTO parent = relationTo(UUID.randomUUID());
        OrganizationalUnitView view = new OrganizationalUnitView();
        view.setParents(List.of(parent));
        OrganizationalUnitDistinctView distinctView = new OrganizationalUnitDistinctView();
        distinctView.setParents(List.of(parent));

        assertEquals(parent.getParent(), mapper.toDTO(view).getParentId());
        assertEquals(parent.getParent(), mapper.toDTO(distinctView).getParentId());
    }

    @Test
    @DisplayName("toDTO should expose the identifier of the first parent when the organizational unit has several parents")
    void testToDTO_shouldMapParentIdWithSeveralParents() {
        OrganizationalUnitRelationViewDTO first = relationTo(UUID.randomUUID());
        OrganizationalUnitRelationViewDTO second = relationTo(UUID.randomUUID());
        OrganizationalUnitView view = new OrganizationalUnitView();
        view.setParents(List.of(first, second));
        view.setParentId(second.getParent());
        OrganizationalUnitDistinctView distinctView = new OrganizationalUnitDistinctView();
        distinctView.setParents(List.of(first, second));

        assertEquals(first.getParent(), mapper.toDTO(view).getParentId());
        assertEquals(first.getParent(), mapper.toDTO(distinctView).getParentId());
    }

    @Test
    @DisplayName("toEntity should default extraParameters to an empty map when the record omits them")
    void testToEntity_shouldDefaultExtraParameters() {
        var userPrincipal = new UserPrincipal();
        userPrincipal.setId(UUID.randomUUID());
        var record = new OrganizationalUnitRecord(UUID.randomUUID(), "Finance", "DEPARTMENT", null);

        var entity = mapper.toEntity(record, userPrincipal);

        assertEquals(Map.of(), entity.getExtraParameters());
    }

    private static OrganizationalUnitRelationViewDTO relationTo(UUID parentId) {
        return OrganizationalUnitRelationViewDTO.builder().id(UUID.randomUUID()).parent(parentId).build();
    }
}
