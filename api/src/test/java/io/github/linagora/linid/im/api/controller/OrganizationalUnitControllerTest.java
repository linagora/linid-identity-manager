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

package io.github.linagora.linid.im.api.controller;

import io.github.linagora.linid.im.api.model.common.AvatarEntity;
import io.github.linagora.linid.im.api.model.common.PeriodRecord;
import io.github.linagora.linid.im.api.model.manager.ManagerDTO;
import io.github.linagora.linid.im.api.model.manager.ManagerMapper;
import io.github.linagora.linid.im.api.model.manager.ManagerRecord;
import io.github.linagora.linid.im.api.model.manager.ManagerViewDTO;
import io.github.linagora.linid.im.api.model.organizationalunit.OrganizationalUnitAccountMapper;
import io.github.linagora.linid.im.api.model.organizationalunit.OrganizationalUnitAccountRecord;
import io.github.linagora.linid.im.api.model.organizationalunit.OrganizationalUnitAccountUpdateRecord;
import io.github.linagora.linid.im.api.model.organizationalunit.OrganizationalUnitMapper;
import io.github.linagora.linid.im.api.model.organizationalunit.OrganizationalUnitReactivationRecord;
import io.github.linagora.linid.im.api.model.organizationalunit.OrganizationalUnitRecord;
import io.github.linagora.linid.im.api.model.organizationalunit.OrganizationalUnitSuspensionRecord;
import io.github.linagora.linid.im.api.model.user.UserPrincipal;
import io.github.linagora.linid.im.api.persistence.model.ManagedResourceTypeEnum;
import io.github.linagora.linid.im.api.persistence.model.Manager;
import io.github.linagora.linid.im.api.persistence.model.ManagerView;
import io.github.linagora.linid.im.api.persistence.model.ManagerViewQueryFilterDto;
import io.github.linagora.linid.im.api.persistence.model.OrganizationalUnit;
import io.github.linagora.linid.im.api.persistence.model.OrganizationalUnitAccount;
import io.github.linagora.linid.im.api.persistence.model.OrganizationalUnitAccountViewQueryFilterDto;
import io.github.linagora.linid.im.api.persistence.model.OrganizationalUnitDistinctView;
import io.github.linagora.linid.im.api.persistence.model.OrganizationalUnitViewQueryFilterDto;
import io.github.linagora.linid.im.api.service.AvatarService;
import io.github.linagora.linid.im.api.service.ManagerService;
import io.github.linagora.linid.im.api.service.OrganizationalUnitService;
import io.github.linagora.linid.im.corelib.exception.ApiException;
import io.github.linagora.linid.im.corelib.i18n.I18nMessage;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageImpl;
import org.springframework.data.domain.Pageable;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;

import java.time.OffsetDateTime;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.doNothing;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertSame;

@ExtendWith(MockitoExtension.class)
@DisplayName("Test class: OrganizationalUnitController")
class OrganizationalUnitControllerTest {

    @Mock
    private AvatarService avatarService;

    @Mock
    private OrganizationalUnitService service;

    @Mock
    private OrganizationalUnitMapper mapper;

    @Mock
    private OrganizationalUnitAccountMapper accountMapper;

    @Mock
    private ManagerService managerService;

    @Mock
    private ManagerMapper managerMapper;

    @Mock
    private PagedResponseStatusResolver pagedResponseStatusResolver;

    @InjectMocks
    private OrganizationalUnitController controller;

    private UserPrincipal userPrincipal;

    @BeforeEach
    void setUp() {
        userPrincipal = new UserPrincipal();
        userPrincipal.setId(UUID.randomUUID());
        userPrincipal.setEmail("admin@example.com");
    }

    @Test
    @DisplayName("Should create organizational unit")
    void testCreate() {
        when(service.create(any(), any())).thenReturn(new OrganizationalUnit());
        var record = new OrganizationalUnitRecord(UUID.randomUUID(), "test", "test", Map.of());

        var response = controller.create(userPrincipal, record);

        assertNotNull(response);
        assertEquals(HttpStatus.CREATED, response.getStatusCode());
    }

    @Test
    @DisplayName("Should find organization units")
    void testFindAll() {
        when(service.findAll(any(), any(), any())).thenReturn(new PageImpl<>(List.of()));
        when(pagedResponseStatusResolver.resolve(any())).thenReturn(ResponseEntity.ok(new PageImpl<>(List.of())));

        var response = controller.findAll(userPrincipal, new OrganizationalUnitViewQueryFilterDto(), Pageable.unpaged());

        assertNotNull(response);
        assertEquals(HttpStatus.OK, response.getStatusCode());
    }

    @Test
    @DisplayName("Should find organization unit accounts")
    void testFindAllAccounts() {
        var uuid = UUID.randomUUID();
        var entity = new OrganizationalUnit();
        entity.setId(uuid);
        doNothing().when(service).existsById(any(), any());
        when(service.findAllAccounts(any(), any(), any())).thenReturn(new PageImpl<>(List.of()));
        when(pagedResponseStatusResolver.resolve(any())).thenReturn(ResponseEntity.ok(new PageImpl<>(List.of())));

        var response = controller.findAllAccounts(
            userPrincipal,
            uuid,
            new OrganizationalUnitAccountViewQueryFilterDto(),
            Pageable.unpaged()
        );

        assertNotNull(response);
        assertEquals(HttpStatus.OK, response.getStatusCode());
    }

    @Test
    @DisplayName("Should attach account to organizational unit")
    void testAttachAccount() {
        when(service.attachAccount(any(), any(), any())).thenReturn(new OrganizationalUnitAccount());
        var record = new OrganizationalUnitAccountRecord(UUID.randomUUID(), UUID.randomUUID(), Map.of());

        var response = controller.attachAccount(userPrincipal, UUID.randomUUID(), record);

        assertNotNull(response);
        assertEquals(HttpStatus.CREATED, response.getStatusCode());
    }

    @Test
    @DisplayName("Should update account relationship")
    void testUpdateAccountRelation() {
        when(service.updateAccountRelation(any(), any(), any(), any())).thenReturn(new OrganizationalUnitAccount());
        var record = new OrganizationalUnitAccountUpdateRecord(null, Map.of());

        var response = controller.updateAccountRelation(userPrincipal, UUID.randomUUID(), UUID.randomUUID(), record);

        assertNotNull(response);
        assertEquals(HttpStatus.OK, response.getStatusCode());
    }

    @Test
    @DisplayName("Should detach account from organizational unit")
    void testDetachAccount() {
        var organizationalUnitId = UUID.randomUUID();
        var accountId = UUID.randomUUID();
        doNothing().when(service).detachAccount(any(), any(), any());

        var response = controller.detachAccount(userPrincipal, organizationalUnitId, accountId);

        assertNotNull(response);
        assertEquals(HttpStatus.NO_CONTENT, response.getStatusCode());
        verify(service).detachAccount(userPrincipal, organizationalUnitId, accountId);
    }

    @Test
    @DisplayName("Should find the managers of an organizational unit through the manager service")
    void testFindAllManagers() {
        var organizationalUnitId = UUID.randomUUID();
        var view = new ManagerView();
        var dto = ManagerViewDTO.builder().id(UUID.randomUUID()).build();
        var filters = new ManagerViewQueryFilterDto();
        var pageable = Pageable.unpaged();
        ResponseEntity<Page<ManagerViewDTO>> expected = ResponseEntity.ok(new PageImpl<>(List.of(dto)));
        when(managerService.findAll(userPrincipal, ManagedResourceTypeEnum.ORGANIZATIONAL_UNIT, organizationalUnitId, filters, pageable))
            .thenReturn(new PageImpl<>(List.of(view)));
        when(managerMapper.toDTO(view)).thenReturn(dto);
        when(pagedResponseStatusResolver.<ManagerViewDTO>resolve(any())).thenReturn(expected);

        var response = controller.findAllManagers(userPrincipal, organizationalUnitId, filters, pageable);

        assertSame(expected, response);
        verify(managerMapper).toDTO(view);
    }

    @Test
    @DisplayName("Should propagate the 404 raised when the organizational unit of the managers does not exist")
    void testFindAllManagers_shouldPropagateUnknownOrganizationalUnit() {
        var organizationalUnitId = UUID.randomUUID();
        var filters = new ManagerViewQueryFilterDto();
        var pageable = Pageable.unpaged();
        when(managerService.findAll(userPrincipal, ManagedResourceTypeEnum.ORGANIZATIONAL_UNIT, organizationalUnitId, filters, pageable))
            .thenThrow(new ApiException(404, I18nMessage.of("error.organizational.unit.not_found")));

        var exception = assertThrows(ApiException.class,
            () -> controller.findAllManagers(userPrincipal, organizationalUnitId, filters, pageable));

        assertEquals(404, exception.getStatusCode());
        verify(pagedResponseStatusResolver, never()).resolve(any());
    }

    @Test
    @DisplayName("Should add a manager to an organizational unit")
    void testAddManager() {
        var organizationalUnitId = UUID.randomUUID();
        var managerRecord = new ManagerRecord(UUID.randomUUID());
        var entity = new Manager();
        var dto = ManagerDTO.builder().id(UUID.randomUUID()).build();
        when(managerService.add(userPrincipal, ManagedResourceTypeEnum.ORGANIZATIONAL_UNIT, organizationalUnitId, managerRecord))
            .thenReturn(entity);
        when(managerMapper.toDTO(entity)).thenReturn(dto);

        var response = controller.addManager(userPrincipal, organizationalUnitId, managerRecord);

        assertEquals(HttpStatus.CREATED, response.getStatusCode());
        assertSame(dto, response.getBody());
    }

    @Test
    @DisplayName("Should remove a manager from an organizational unit")
    void testRemoveManager() {
        var organizationalUnitId = UUID.randomUUID();
        var accountId = UUID.randomUUID();

        var response = controller.removeManager(userPrincipal, organizationalUnitId, accountId);

        assertEquals(HttpStatus.NO_CONTENT, response.getStatusCode());
        assertNull(response.getBody());
        verify(managerService).remove(userPrincipal, ManagedResourceTypeEnum.ORGANIZATIONAL_UNIT, organizationalUnitId, accountId);
    }

    @Test
    @DisplayName("Should find organizational unit by id")
    void testFindById() {
        when(service.findViewById(any(), any())).thenReturn(new OrganizationalUnitDistinctView());

        var response = controller.findById(userPrincipal, UUID.randomUUID());

        assertNotNull(response);
        assertEquals(HttpStatus.OK, response.getStatusCode());
    }

    @Test
    @DisplayName("Should update organizational unit")
    void testUpdate() {
        when(service.update(any(), any(), any())).thenReturn(new OrganizationalUnit());

        var response = controller.update(userPrincipal, UUID.randomUUID(), new OrganizationalUnitRecord(UUID.randomUUID(), "test", "test", Map.of()));

        assertNotNull(response);
        assertEquals(HttpStatus.OK, response.getStatusCode());
    }

    @Test
    @DisplayName("Should suspend organizational unit")
    void testSuspend() {
        var id = UUID.randomUUID();
        when(service.suspend(any(), any(), any())).thenReturn(new OrganizationalUnitDistinctView());

        var record = new OrganizationalUnitSuspensionRecord(
            new PeriodRecord(OffsetDateTime.parse("2100-01-01T00:00:00Z"), null), "REASON", null, null);
        var response = controller.suspend(userPrincipal, id, record);

        assertNotNull(response);
        assertEquals(HttpStatus.OK, response.getStatusCode());
        verify(service).suspend(userPrincipal, id, record);
    }

    @Test
    @DisplayName("Should reactivate organizational unit")
    void testReactivate() {
        var id = UUID.randomUUID();
        when(service.reactivate(any(), any(), any())).thenReturn(new OrganizationalUnitDistinctView());

        var record = new OrganizationalUnitReactivationRecord("Merger completed");
        var response = controller.reactivate(userPrincipal, id, record);

        assertNotNull(response);
        assertEquals(HttpStatus.OK, response.getStatusCode());
        verify(service).reactivate(userPrincipal, id, record);
    }

    @Test
    @DisplayName("Should delete organizational unit by id")
    void testDeleteById() {
        var id = UUID.randomUUID();
        doNothing().when(service).deleteById(any(), any());

        var response = controller.deleteById(userPrincipal, id);

        assertNotNull(response);
        assertEquals(HttpStatus.NO_CONTENT, response.getStatusCode());
        verify(avatarService).deleteQuietly(AvatarEntity.ORGANIZATIONAL_UNITS, id);
    }
}
