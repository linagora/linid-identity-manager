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

package io.github.linagora.linid.im.api.service;

import io.github.linagora.linid.im.api.model.user.UserPrincipal;
import io.github.linagora.linid.im.api.persistence.interceptor.RlsInterceptor;
import io.github.linagora.linid.im.api.persistence.model.AccountPermissionViewProjection;
import io.github.linagora.linid.im.api.persistence.model.AccountPermissionTypeEnum;
import io.github.linagora.linid.im.api.persistence.repository.AccountPermissionViewRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.util.List;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.Mockito.inOrder;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
@DisplayName("Test class: UserPermissionServiceImpl")
class UserPermissionServiceImplTest {

    @Mock
    private AccountPermissionViewRepository accountPermissionViewRepository;

    @Mock
    private RlsInterceptor rlsInterceptor;

    @InjectMocks
    private UserPermissionServiceImpl service;

    private UserPrincipal userPrincipal;

    @BeforeEach
    void setUp() {
        userPrincipal = new UserPrincipal();
        userPrincipal.setId(UUID.randomUUID());
        userPrincipal.setEmail("user@example.com");
    }

    private AccountPermissionViewProjection permission(final AccountPermissionTypeEnum type, final String value) {
        return new AccountPermissionViewProjection(type, value);
    }

    @Test
    @DisplayName("findByUser should set the RLS context, then read the permissions of the caller only")
    void testFindByUser_shouldSecurizeThenFilterOnCaller() {
        when(accountPermissionViewRepository.findAllByAccountId(userPrincipal.getId()))
            .thenReturn(List.of());

        service.findByUser(userPrincipal);

        var inOrder = inOrder(rlsInterceptor, accountPermissionViewRepository);
        inOrder.verify(rlsInterceptor).securize(userPrincipal);
        inOrder.verify(accountPermissionViewRepository).findAllByAccountId(userPrincipal.getId());
    }

    @Test
    @DisplayName("findByUser should put each permission in the list of its type, keeping the order of the view")
    void testFindByUser_shouldGroupPermissionsByType() {
        var organizationalUnitId = UUID.randomUUID();
        var childOrganizationalUnitId = UUID.randomUUID();
        var groupId = UUID.randomUUID();
        var applicationId = UUID.randomUUID();
        when(accountPermissionViewRepository.findAllByAccountId(userPrincipal.getId()))
            .thenReturn(List.of(
                permission(AccountPermissionTypeEnum.ORGANIZATIONAL_UNIT, organizationalUnitId.toString()),
                permission(AccountPermissionTypeEnum.GLOBAL_ROLE, "GROUPS_ADMIN"),
                permission(AccountPermissionTypeEnum.APPLICATION, applicationId.toString()),
                permission(AccountPermissionTypeEnum.GROUP, groupId.toString()),
                permission(AccountPermissionTypeEnum.GLOBAL_ROLE, "ROLES_AUDITOR"),
                permission(AccountPermissionTypeEnum.ORGANIZATIONAL_UNIT, childOrganizationalUnitId.toString())
            ));

        var result = service.findByUser(userPrincipal);

        assertEquals(userPrincipal.getId(), result.getAccountId());
        assertFalse(result.isSuperAdmin());
        assertEquals(List.of("GROUPS_ADMIN", "ROLES_AUDITOR"), result.getGlobalRoles());
        assertEquals(List.of(organizationalUnitId, childOrganizationalUnitId), result.getOrganizationalUnitIds());
        assertEquals(List.of(groupId), result.getGroupIds());
        assertEquals(List.of(applicationId), result.getApplicationIds());
    }

    @Test
    @DisplayName("findByUser should return empty lists, not null, to a user without any permission")
    void testFindByUser_shouldReturnEmptyListsWithoutPermission() {
        when(accountPermissionViewRepository.findAllByAccountId(userPrincipal.getId()))
            .thenReturn(List.of());

        var result = service.findByUser(userPrincipal);

        assertEquals(userPrincipal.getId(), result.getAccountId());
        assertFalse(result.isSuperAdmin());
        assertEquals(List.of(), result.getGlobalRoles());
        assertEquals(List.of(), result.getOrganizationalUnitIds());
        assertEquals(List.of(), result.getGroupIds());
        assertEquals(List.of(), result.getApplicationIds());
    }

    @Test
    @DisplayName("findByUser should flag the SUPER_ADMIN and keep its stored permissions")
    void testFindByUser_shouldFlagSuperAdminAndKeepStoredPermissions() {
        userPrincipal.setSuperAdmin(true);
        when(accountPermissionViewRepository.findAllByAccountId(userPrincipal.getId()))
            .thenReturn(List.of(permission(AccountPermissionTypeEnum.GLOBAL_ROLE, "ACCOUNTS_AUDITOR")));

        var result = service.findByUser(userPrincipal);

        assertEquals(userPrincipal.getId(), result.getAccountId());
        assertTrue(result.isSuperAdmin());
        assertEquals(List.of("ACCOUNTS_AUDITOR"), result.getGlobalRoles());
    }

    @Test
    @DisplayName("findByUser should flag the SUPER_ADMIN even without any stored permission")
    void testFindByUser_shouldFlagSuperAdminWithoutStoredPermission() {
        userPrincipal.setSuperAdmin(true);
        when(accountPermissionViewRepository.findAllByAccountId(userPrincipal.getId()))
            .thenReturn(List.of());

        var result = service.findByUser(userPrincipal);

        assertEquals(userPrincipal.getId(), result.getAccountId());
        assertTrue(result.isSuperAdmin());
        assertEquals(List.of(), result.getGlobalRoles());
        assertEquals(List.of(), result.getOrganizationalUnitIds());
        assertEquals(List.of(), result.getGroupIds());
        assertEquals(List.of(), result.getApplicationIds());
    }
}
