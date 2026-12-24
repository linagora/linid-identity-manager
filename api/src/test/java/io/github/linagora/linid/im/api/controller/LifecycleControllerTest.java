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

import io.github.linagora.linid.im.api.model.common.PeriodRecord;
import io.github.linagora.linid.im.api.model.lifecycle.LifecycleActivationRecord;
import io.github.linagora.linid.im.api.model.lifecycle.LifecycleDTO;
import io.github.linagora.linid.im.api.model.lifecycle.LifecycleDeactivationRecord;
import io.github.linagora.linid.im.api.model.lifecycle.LifecycleMapper;
import io.github.linagora.linid.im.api.model.lifecycle.LifecycleReactivationRecord;
import io.github.linagora.linid.im.api.model.lifecycle.LifecycleSuspensionRecord;
import io.github.linagora.linid.im.api.model.lifecycle.LifecycleValidityRecord;
import io.github.linagora.linid.im.api.model.user.UserPrincipal;
import io.github.linagora.linid.im.api.persistence.model.Lifecycle;
import io.github.linagora.linid.im.api.service.LifecycleService;
import java.time.OffsetDateTime;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertSame;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
@DisplayName("Test class: LifecycleController")
class LifecycleControllerTest {

    private static final UUID ACCOUNT_ID = UUID.fromString("00000000-0000-0000-0000-0000000000aa");
    private static final UUID OU_ID = UUID.fromString("00000000-0000-0000-0000-0000000000bb");
    private static final OffsetDateTime START = OffsetDateTime.parse("2100-01-01T00:00:00Z");

    @Mock
    private LifecycleService lifecycleService;

    @Mock
    private LifecycleMapper lifecycleMapper;

    @InjectMocks
    private LifecycleController lifecycleController;

    private UserPrincipal userPrincipal;
    private Lifecycle lifecycle;
    private LifecycleDTO dto;

    @BeforeEach
    void setUp() {
        userPrincipal = new UserPrincipal();
        userPrincipal.setEmail("admin@example.com");
        lifecycle = new Lifecycle();
        dto = new LifecycleDTO();
    }

    @Test
    @DisplayName("suspendAccount should answer 200 with the lifecycle of the suspended account")
    void testSuspendAccount_shouldReturn200WithLifecycle() {
        var record = new LifecycleSuspensionRecord(new PeriodRecord(START, null), "REASON", "SUBREASON", null);
        when(lifecycleService.suspendAccount(userPrincipal, ACCOUNT_ID, record)).thenReturn(lifecycle);
        when(lifecycleMapper.toDTO(lifecycle)).thenReturn(dto);

        ResponseEntity<LifecycleDTO> response = lifecycleController.suspendAccount(userPrincipal, ACCOUNT_ID, record);

        assertEquals(HttpStatus.OK, response.getStatusCode());
        assertSame(dto, response.getBody());
    }

    @Test
    @DisplayName("suspendOrganizationalUnit should answer 200 with the lifecycle of the suspended organizational unit")
    void testSuspendOrganizationalUnit_shouldReturn200WithLifecycle() {
        var record = new LifecycleSuspensionRecord(new PeriodRecord(START, null), "REASON", "SUBREASON", null);
        when(lifecycleService.suspendOrganizationalUnit(userPrincipal, OU_ID, record)).thenReturn(lifecycle);
        when(lifecycleMapper.toDTO(lifecycle)).thenReturn(dto);

        ResponseEntity<LifecycleDTO> response =
            lifecycleController.suspendOrganizationalUnit(userPrincipal, OU_ID, record);

        assertEquals(HttpStatus.OK, response.getStatusCode());
        assertSame(dto, response.getBody());
    }

    @Test
    @DisplayName("reactivateAccount should answer 200 with the lifecycle of the reactivated account")
    void testReactivateAccount_shouldReturn200WithLifecycle() {
        var record = new LifecycleReactivationRecord("Investigation closed", null);
        when(lifecycleService.reactivateAccount(userPrincipal, ACCOUNT_ID, record)).thenReturn(lifecycle);
        when(lifecycleMapper.toDTO(lifecycle)).thenReturn(dto);

        ResponseEntity<LifecycleDTO> response =
            lifecycleController.reactivateAccount(userPrincipal, ACCOUNT_ID, record);

        assertEquals(HttpStatus.OK, response.getStatusCode());
        assertSame(dto, response.getBody());
    }

    @Test
    @DisplayName("reactivateOrganizationalUnit should answer 200 with the lifecycle of the organizational unit")
    void testReactivateOrganizationalUnit_shouldReturn200WithLifecycle() {
        var record = new LifecycleReactivationRecord("Investigation closed", null);
        when(lifecycleService.reactivateOrganizationalUnit(userPrincipal, OU_ID, record)).thenReturn(lifecycle);
        when(lifecycleMapper.toDTO(lifecycle)).thenReturn(dto);

        ResponseEntity<LifecycleDTO> response =
            lifecycleController.reactivateOrganizationalUnit(userPrincipal, OU_ID, record);

        assertEquals(HttpStatus.OK, response.getStatusCode());
        assertSame(dto, response.getBody());
    }

    @Test
    @DisplayName("deactivate should answer 200 with the lifecycle of the deactivated account")
    void testDeactivate_shouldReturn200WithLifecycle() {
        var record = new LifecycleDeactivationRecord(START, "REASON", "SUBREASON", null);
        when(lifecycleService.deactivate(userPrincipal, ACCOUNT_ID, record)).thenReturn(lifecycle);
        when(lifecycleMapper.toDTO(lifecycle)).thenReturn(dto);

        ResponseEntity<LifecycleDTO> response = lifecycleController.deactivate(userPrincipal, ACCOUNT_ID, record);

        assertEquals(HttpStatus.OK, response.getStatusCode());
        assertSame(dto, response.getBody());
    }

    @Test
    @DisplayName("activate should answer 200 with the lifecycle of the activated account")
    void testActivate_shouldReturn200WithLifecycle() {
        var record = new LifecycleActivationRecord(OffsetDateTime.now());
        when(lifecycleService.activate(userPrincipal, ACCOUNT_ID, record)).thenReturn(lifecycle);
        when(lifecycleMapper.toDTO(lifecycle)).thenReturn(dto);

        ResponseEntity<LifecycleDTO> response = lifecycleController.activate(userPrincipal, ACCOUNT_ID, record);

        assertEquals(HttpStatus.OK, response.getStatusCode());
        assertSame(dto, response.getBody());
    }

    @Test
    @DisplayName("scheduleActivation should answer 200 with the lifecycle of the account")
    void testScheduleActivation_shouldReturn200WithLifecycle() {
        var record = new LifecycleValidityRecord(START);
        when(lifecycleService.scheduleActivation(userPrincipal, ACCOUNT_ID, record)).thenReturn(lifecycle);
        when(lifecycleMapper.toDTO(lifecycle)).thenReturn(dto);

        ResponseEntity<LifecycleDTO> response =
            lifecycleController.scheduleActivation(userPrincipal, ACCOUNT_ID, record);

        assertEquals(HttpStatus.OK, response.getStatusCode());
        assertSame(dto, response.getBody());
    }
}
