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

import io.github.linagora.linid.im.api.model.common.CommonMapper;
import io.github.linagora.linid.im.api.model.common.PeriodRecord;
import io.github.linagora.linid.im.api.model.lifecycle.LifecycleActivationRecord;
import io.github.linagora.linid.im.api.model.lifecycle.LifecycleDeactivationRecord;
import io.github.linagora.linid.im.api.model.lifecycle.LifecycleMapperImpl;
import io.github.linagora.linid.im.api.model.lifecycle.LifecycleReactivationRecord;
import io.github.linagora.linid.im.api.model.lifecycle.LifecycleSuspensionRecord;
import io.github.linagora.linid.im.api.model.lifecycle.LifecycleValidityRecord;
import io.github.linagora.linid.im.api.model.user.UserPrincipal;
import io.github.linagora.linid.im.api.persistence.interceptor.RlsInterceptor;
import io.github.linagora.linid.im.api.persistence.model.Lifecycle;
import io.github.linagora.linid.im.api.persistence.repository.AccountRepository;
import io.github.linagora.linid.im.api.persistence.repository.LifecycleRepository;
import io.github.linagora.linid.im.api.persistence.repository.OrganizationalUnitRepository;
import io.github.linagora.linid.im.api.service.validation.AccountActivationValidator;
import io.github.linagora.linid.im.api.service.validation.AccountDeactivationValidator;
import io.github.linagora.linid.im.api.service.validation.AccountReactivationValidator;
import io.github.linagora.linid.im.api.service.validation.AccountSuspensionValidator;
import io.github.linagora.linid.im.api.service.validation.AccountValidityValidator;
import io.github.linagora.linid.im.api.service.validation.LifecycleRequestValidator;
import io.github.linagora.linid.im.api.service.validation.OrganizationalUnitReactivationValidator;
import io.github.linagora.linid.im.api.service.validation.OrganizationalUnitSuspensionValidator;
import io.github.linagora.linid.im.corelib.exception.ApiException;
import io.github.linagora.linid.im.corelib.i18n.I18nMessage;
import java.lang.reflect.Field;
import java.time.OffsetDateTime;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.Spy;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.http.HttpStatus;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertSame;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.inOrder;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
@DisplayName("Test class: LifecycleServiceImpl")
class LifecycleServiceImplTest {

    private static final UUID ADMIN_ID = UUID.fromString("00000000-0000-0000-0000-000000000001");
    private static final UUID ACCOUNT_ID = UUID.fromString("00000000-0000-0000-0000-0000000000aa");
    private static final UUID OU_ID = UUID.fromString("00000000-0000-0000-0000-0000000000bb");
    private static final OffsetDateTime START = OffsetDateTime.parse("2100-01-01T00:00:00Z");

    @Mock
    private LifecycleRepository lifecycleRepository;
    @Mock
    private AccountRepository accountRepository;
    @Mock
    private OrganizationalUnitRepository organizationalUnitRepository;
    @Spy
    private LifecycleMapperImpl lifecycleMapper = new LifecycleMapperImpl();
    @Spy
    private CommonMapper commonMapper = new CommonMapper();
    @Spy
    private LifecycleRequestValidator lifecycleRequestValidator = new LifecycleRequestValidator();
    @Mock
    private AccountSuspensionValidator accountSuspensionValidator;
    @Mock
    private AccountDeactivationValidator accountDeactivationValidator;
    @Mock
    private AccountReactivationValidator accountReactivationValidator;
    @Mock
    private AccountActivationValidator accountActivationValidator;
    @Mock
    private AccountValidityValidator accountValidityValidator;
    @Mock
    private OrganizationalUnitSuspensionValidator organizationalUnitSuspensionValidator;
    @Mock
    private OrganizationalUnitReactivationValidator organizationalUnitReactivationValidator;
    @Mock
    private RlsInterceptor rlsInterceptor;

    @InjectMocks
    private LifecycleServiceImpl lifecycleService;
    private UserPrincipal userPrincipal;

    @BeforeEach
    void setUp() throws NoSuchFieldException, IllegalAccessException {
        Field generatedCommonMapper = LifecycleMapperImpl.class.getDeclaredField("commonMapper");
        generatedCommonMapper.setAccessible(true);
        generatedCommonMapper.set(lifecycleMapper, commonMapper);
        userPrincipal = new UserPrincipal();
        userPrincipal.setId(ADMIN_ID);
        userPrincipal.setEmail("admin@example.com");
    }

    private void givenAccountLifecycle(final Lifecycle lifecycle) {
        when(accountRepository.existsById(ACCOUNT_ID)).thenReturn(true);
        when(lifecycleRepository.findByAccountId(ACCOUNT_ID)).thenReturn(Optional.of(lifecycle));
        when(lifecycleRepository.saveAndFlush(lifecycle)).thenReturn(lifecycle);
    }

    private void givenOrganizationalUnitLifecycle(final Lifecycle lifecycle) {
        when(organizationalUnitRepository.existsById(OU_ID)).thenReturn(true);
        when(lifecycleRepository.findByOrganizationalUnitId(OU_ID)).thenReturn(Optional.of(lifecycle));
        when(lifecycleRepository.saveAndFlush(lifecycle)).thenReturn(lifecycle);
    }

    private static LifecycleSuspensionRecord accountSuspension() {
        return new LifecycleSuspensionRecord(ACCOUNT_ID, null, new PeriodRecord(START, null), "REASON", "SUBREASON",
            "comment");
    }

    private static LifecycleSuspensionRecord organizationalUnitSuspension() {
        return new LifecycleSuspensionRecord(null, OU_ID, new PeriodRecord(START, START.plusDays(5)),
            "REORGANIZATION", "MERGER", "comment");
    }

    @Test
    @DisplayName("suspend should throw 400, before any query, when the request targets no account and no "
        + "organizational unit")
    void testSuspend_shouldThrow400WithoutTarget() {
        var record = new LifecycleSuspensionRecord(null, null, new PeriodRecord(START, null), "REASON", "SUBREASON",
            "comment");

        ApiException ex = assertThrows(ApiException.class, () -> lifecycleService.suspend(userPrincipal, record));

        assertEquals(400, ex.getStatusCode());
        assertEquals("error.lifecycle.target_invalid", ex.getError().key());
        verifyNoInteractions(accountRepository, organizationalUnitRepository, lifecycleRepository);
    }

    @Test
    @DisplayName("suspend should throw 400, before any query, when the request targets both an account and an "
        + "organizational unit")
    void testSuspend_shouldThrow400WithBothTargets() {
        var record = new LifecycleSuspensionRecord(ACCOUNT_ID, OU_ID, new PeriodRecord(START, null), "REASON",
            "SUBREASON", "comment");

        ApiException ex = assertThrows(ApiException.class, () -> lifecycleService.suspend(userPrincipal, record));

        assertEquals(400, ex.getStatusCode());
        assertEquals("error.lifecycle.target_invalid", ex.getError().key());
        verifyNoInteractions(accountRepository, organizationalUnitRepository, lifecycleRepository);
    }

    @Test
    @DisplayName("suspend should throw 404 when the account is not found")
    void testSuspend_shouldThrow404WhenAccountNotFound() {
        when(accountRepository.existsById(ACCOUNT_ID)).thenReturn(false);

        ApiException ex = assertThrows(ApiException.class,
            () -> lifecycleService.suspend(userPrincipal, accountSuspension()));

        assertEquals(404, ex.getStatusCode());
        assertEquals("error.account.not_found", ex.getError().key());
        verify(accountSuspensionValidator, never()).validate(any(), any(), any());
        verify(lifecycleRepository, never()).saveAndFlush(any());
    }

    @Test
    @DisplayName("suspend should throw 404 when the account has no lifecycle")
    void testSuspend_shouldThrow404WhenAccountLifecycleNotFound() {
        when(accountRepository.existsById(ACCOUNT_ID)).thenReturn(true);
        when(lifecycleRepository.findByAccountId(ACCOUNT_ID)).thenReturn(Optional.empty());

        ApiException ex = assertThrows(ApiException.class,
            () -> lifecycleService.suspend(userPrincipal, accountSuspension()));

        assertEquals(404, ex.getStatusCode());
        assertEquals("error.account.status.not_found", ex.getError().key());
        verify(accountSuspensionValidator, never()).validate(any(), any(), any());
        verify(lifecycleRepository, never()).saveAndFlush(any());
    }

    @Test
    @DisplayName("suspend should propagate the exception thrown by the account suspension validator")
    void testSuspend_shouldPropagateAccountValidatorFailure() {
        var existing = new Lifecycle();
        var record = accountSuspension();
        when(accountRepository.existsById(ACCOUNT_ID)).thenReturn(true);
        when(lifecycleRepository.findByAccountId(ACCOUNT_ID)).thenReturn(Optional.of(existing));
        doThrow(new ApiException(HttpStatus.BAD_REQUEST.value(),
            I18nMessage.of("error.account.status.suspension_start_in_past", Map.of("id", ACCOUNT_ID.toString()))))
            .when(accountSuspensionValidator).validate(existing, record, ACCOUNT_ID);

        ApiException ex = assertThrows(ApiException.class, () -> lifecycleService.suspend(userPrincipal, record));

        assertEquals(400, ex.getStatusCode());
        assertEquals("error.account.status.suspension_start_in_past", ex.getError().key());
        verify(lifecycleRepository, never()).saveAndFlush(any());
    }

    @Test
    @DisplayName("suspend should apply the suspension fields of an account, save and return the lifecycle")
    void testSuspend_shouldApplyAccountFieldsAndSave() {
        var existing = new Lifecycle();
        var record = accountSuspension();
        givenAccountLifecycle(existing);

        Lifecycle result = lifecycleService.suspend(userPrincipal, record);

        assertSame(existing, result);
        assertEquals(START, commonMapper.startOf(existing.getSuspensionPeriod()));
        assertEquals("REASON", existing.getSuspensionReason());
        assertEquals("SUBREASON", existing.getSuspensionSubreason());
        assertEquals("comment", existing.getSuspensionComment());
        assertEquals(ADMIN_ID, existing.getUpdatedBy());
        verify(accountSuspensionValidator).validate(existing, record, ACCOUNT_ID);
        verify(organizationalUnitSuspensionValidator, never()).validate(any(), any(), any());

        var inOrder = inOrder(rlsInterceptor, accountRepository, lifecycleRepository);
        inOrder.verify(rlsInterceptor).securize(userPrincipal);
        inOrder.verify(accountRepository).existsById(ACCOUNT_ID);
        inOrder.verify(lifecycleRepository).saveAndFlush(existing);
    }

    @Test
    @DisplayName("suspend should throw 404 when the organizational unit is not found")
    void testSuspend_shouldThrow404WhenOrganizationalUnitNotFound() {
        when(organizationalUnitRepository.existsById(OU_ID)).thenReturn(false);

        ApiException ex = assertThrows(ApiException.class,
            () -> lifecycleService.suspend(userPrincipal, organizationalUnitSuspension()));

        assertEquals(404, ex.getStatusCode());
        assertEquals("error.organizational.unit.not_found", ex.getError().key());
        assertEquals(OU_ID.toString(), ex.getError().context().get("id"));
        verify(lifecycleRepository, never()).saveAndFlush(any());
    }

    @Test
    @DisplayName("suspend should throw 404 when the organizational unit has no lifecycle")
    void testSuspend_shouldThrow404WhenOrganizationalUnitLifecycleNotFound() {
        when(organizationalUnitRepository.existsById(OU_ID)).thenReturn(true);
        when(lifecycleRepository.findByOrganizationalUnitId(OU_ID)).thenReturn(Optional.empty());

        ApiException ex = assertThrows(ApiException.class,
            () -> lifecycleService.suspend(userPrincipal, organizationalUnitSuspension()));

        assertEquals(404, ex.getStatusCode());
        assertEquals("error.organizational.unit.status.not_found", ex.getError().key());
        verify(lifecycleRepository, never()).saveAndFlush(any());
    }

    @Test
    @DisplayName("suspend should apply the suspension fields of an organizational unit, save and return the lifecycle")
    void testSuspend_shouldApplyOrganizationalUnitFieldsAndSave() {
        var existing = Lifecycle.builder().id(UUID.randomUUID()).organizationalUnitId(OU_ID).build();
        var record = organizationalUnitSuspension();
        givenOrganizationalUnitLifecycle(existing);

        Lifecycle result = lifecycleService.suspend(userPrincipal, record);

        assertSame(existing, result);
        assertEquals(START, commonMapper.startOf(existing.getSuspensionPeriod()));
        assertEquals(START.plusDays(5), commonMapper.endOf(existing.getSuspensionPeriod()));
        assertEquals("REORGANIZATION", existing.getSuspensionReason());
        assertEquals("MERGER", existing.getSuspensionSubreason());
        assertEquals("comment", existing.getSuspensionComment());
        assertEquals(OU_ID, existing.getOrganizationalUnitId());
        assertEquals(ADMIN_ID, existing.getUpdatedBy());
        verify(organizationalUnitSuspensionValidator).validate(existing, record, OU_ID);
        verify(accountSuspensionValidator, never()).validate(any(), any(), any());

        var inOrder = inOrder(rlsInterceptor, organizationalUnitRepository, lifecycleRepository);
        inOrder.verify(rlsInterceptor).securize(userPrincipal);
        inOrder.verify(organizationalUnitRepository).existsById(OU_ID);
        inOrder.verify(lifecycleRepository).saveAndFlush(existing);
    }

    @Test
    @DisplayName("reactivate should propagate the exception thrown by the account reactivation validator")
    void testReactivate_shouldPropagateAccountValidatorFailure() {
        var existing = new Lifecycle();
        var record = new LifecycleReactivationRecord(ACCOUNT_ID, null, "comment", null);
        when(accountRepository.existsById(ACCOUNT_ID)).thenReturn(true);
        when(lifecycleRepository.findByAccountId(ACCOUNT_ID)).thenReturn(Optional.of(existing));
        doThrow(new ApiException(HttpStatus.BAD_REQUEST.value(),
            I18nMessage.of("error.account.status.nothing_to_reactivate", Map.of("id", ACCOUNT_ID.toString()))))
            .when(accountReactivationValidator).validate(existing, record, ACCOUNT_ID);

        ApiException ex = assertThrows(ApiException.class, () -> lifecycleService.reactivate(userPrincipal, record));

        assertEquals(400, ex.getStatusCode());
        assertEquals("error.account.status.nothing_to_reactivate", ex.getError().key());
        verify(lifecycleRepository, never()).saveAndFlush(any());
    }

    @Test
    @DisplayName("reactivate should close the started suspension of an account, save and return the lifecycle")
    void testReactivate_shouldCloseStartedSuspensionOfAccount() {
        var existing = new Lifecycle();
        OffsetDateTime suspensionStart = OffsetDateTime.now().minusDays(1);
        existing.setSuspensionPeriod(commonMapper.toRange(new PeriodRecord(suspensionStart, null)));
        existing.setSuspensionReason("REASON");
        var record = new LifecycleReactivationRecord(ACCOUNT_ID, null, "comment", null);
        givenAccountLifecycle(existing);

        Lifecycle result = lifecycleService.reactivate(userPrincipal, record);

        assertSame(existing, result);
        assertEquals(suspensionStart.toInstant(), commonMapper.startOf(existing.getSuspensionPeriod()).toInstant());
        assertNotNull(commonMapper.endOf(existing.getSuspensionPeriod()));
        assertNull(existing.getSuspensionReason());
        assertEquals("comment", existing.getReactivationComment());
        assertEquals(ADMIN_ID, existing.getUpdatedBy());
        verify(accountReactivationValidator).validate(existing, record, ACCOUNT_ID);
        verify(lifecycleRepository).saveAndFlush(existing);
    }

    @Test
    @DisplayName("reactivate should cancel a scheduled suspension")
    void testReactivate_shouldCancelScheduledSuspension() {
        var existing = new Lifecycle();
        existing.setSuspensionPeriod(commonMapper.toRange(new PeriodRecord(START, null)));
        var record = new LifecycleReactivationRecord(ACCOUNT_ID, null, "comment", null);
        givenAccountLifecycle(existing);

        lifecycleService.reactivate(userPrincipal, record);

        assertNull(existing.getSuspensionPeriod());
    }

    @Test
    @DisplayName("reactivate should push the validity end of a deactivated account and preserve its deactivation "
        + "fields")
    void testReactivate_shouldPushValidityEndOfDeactivatedAccount() {
        var existing = new Lifecycle();
        OffsetDateTime validityStart = OffsetDateTime.now().minusDays(30);
        existing.setValidityPeriod(commonMapper.toRange(
            new PeriodRecord(validityStart, OffsetDateTime.now().minusDays(1))));
        existing.setDeactivationReason("REASON");
        existing.setDeactivationSubreason("SUBREASON");
        existing.setDeactivationComment("deactivation comment");
        OffsetDateTime newEnd = OffsetDateTime.now().plusYears(1);
        var record = new LifecycleReactivationRecord(ACCOUNT_ID, null, "comment", newEnd);
        givenAccountLifecycle(existing);

        lifecycleService.reactivate(userPrincipal, record);

        assertEquals(validityStart.toInstant(), commonMapper.startOf(existing.getValidityPeriod()).toInstant());
        assertEquals(newEnd.toInstant(), commonMapper.endOf(existing.getValidityPeriod()).toInstant());
        assertEquals("comment", existing.getReactivationComment());
        assertEquals("REASON", existing.getDeactivationReason());
        assertEquals("SUBREASON", existing.getDeactivationSubreason());
        assertEquals("deactivation comment", existing.getDeactivationComment());
        verify(lifecycleRepository).saveAndFlush(existing);
    }

    @Test
    @DisplayName("reactivate should lift the suspension of an organizational unit, save and return the lifecycle")
    void testReactivate_shouldLiftSuspensionOfOrganizationalUnit() {
        var existing = Lifecycle.builder()
            .organizationalUnitId(OU_ID)
            .suspensionPeriod(commonMapper.toRange(new PeriodRecord(OffsetDateTime.now().minusDays(5), null)))
            .suspensionReason("REORGANIZATION")
            .build();
        var record = new LifecycleReactivationRecord(null, OU_ID, "reactivation comment", null);
        givenOrganizationalUnitLifecycle(existing);

        Lifecycle result = lifecycleService.reactivate(userPrincipal, record);

        assertSame(existing, result);
        assertNotNull(commonMapper.endOf(existing.getSuspensionPeriod()));
        assertNull(existing.getSuspensionReason());
        assertEquals("reactivation comment", existing.getReactivationComment());
        assertEquals(ADMIN_ID, existing.getUpdatedBy());
        verify(organizationalUnitReactivationValidator).validate(existing, record, OU_ID);
        verify(accountReactivationValidator, never()).validate(any(), any(), any());

        var inOrder = inOrder(rlsInterceptor, organizationalUnitRepository, lifecycleRepository);
        inOrder.verify(rlsInterceptor).securize(userPrincipal);
        inOrder.verify(organizationalUnitRepository).existsById(OU_ID);
        inOrder.verify(lifecycleRepository).saveAndFlush(existing);
    }

    @Test
    @DisplayName("reactivate should throw 400, before any query, when a validity end is given for an organizational "
        + "unit")
    void testReactivate_shouldThrow400WhenValidityEndGivenForOrganizationalUnit() {
        var record = new LifecycleReactivationRecord(null, OU_ID, "comment", START);

        ApiException ex = assertThrows(ApiException.class, () -> lifecycleService.reactivate(userPrincipal, record));

        assertEquals(400, ex.getStatusCode());
        assertEquals("error.lifecycle.account_field", ex.getError().key());
        assertEquals("validityEnd", ex.getError().context().get("field"));
        verifyNoInteractions(organizationalUnitRepository, lifecycleRepository);
    }

    @Test
    @DisplayName("deactivate should throw 400, before any query, when the request targets an organizational unit")
    void testDeactivate_shouldThrow400ForOrganizationalUnit() {
        var record = new LifecycleDeactivationRecord(null, OU_ID, START, "REASON", "SUBREASON", "comment");

        ApiException ex = assertThrows(ApiException.class, () -> lifecycleService.deactivate(userPrincipal, record));

        assertEquals(400, ex.getStatusCode());
        assertEquals("error.lifecycle.account_only", ex.getError().key());
        assertEquals("deactivate", ex.getError().context().get("action"));
        verifyNoInteractions(organizationalUnitRepository, lifecycleRepository);
    }

    @Test
    @DisplayName("deactivate should throw 400, before any query, when the deactivation date of an account is missing")
    void testDeactivate_shouldThrow400WhenDeactivationAtMissing() {
        var record = new LifecycleDeactivationRecord(ACCOUNT_ID, null, null, "REASON", "SUBREASON", "comment");

        ApiException ex = assertThrows(ApiException.class, () -> lifecycleService.deactivate(userPrincipal, record));

        assertEquals(400, ex.getStatusCode());
        assertEquals("error.lifecycle.field_required", ex.getError().key());
        assertEquals("deactivationAt", ex.getError().context().get("field"));
        verifyNoInteractions(accountRepository, lifecycleRepository);
    }

    @ParameterizedTest
    @ValueSource(strings = {"", " "})
    @DisplayName("deactivate should throw 400, before any query, when the reason of an account is blank")
    void testDeactivate_shouldThrow400WhenReasonBlank(final String reason) {
        var record = new LifecycleDeactivationRecord(ACCOUNT_ID, null, START, reason, "SUBREASON", "comment");

        ApiException ex = assertThrows(ApiException.class, () -> lifecycleService.deactivate(userPrincipal, record));

        assertEquals(400, ex.getStatusCode());
        assertEquals("error.lifecycle.field_required", ex.getError().key());
        assertEquals("reason", ex.getError().context().get("field"));
        verifyNoInteractions(accountRepository, lifecycleRepository);
    }

    @Test
    @DisplayName("deactivate should throw 400, before any query, when the subreason of an account is missing")
    void testDeactivate_shouldThrow400WhenSubreasonMissing() {
        var record = new LifecycleDeactivationRecord(ACCOUNT_ID, null, START, "REASON", null, "comment");

        ApiException ex = assertThrows(ApiException.class, () -> lifecycleService.deactivate(userPrincipal, record));

        assertEquals(400, ex.getStatusCode());
        assertEquals("error.lifecycle.field_required", ex.getError().key());
        assertEquals("subreason", ex.getError().context().get("field"));
        verifyNoInteractions(accountRepository, lifecycleRepository);
    }

    @Test
    @DisplayName("deactivate should throw 404 when the account is not found")
    void testDeactivate_shouldThrow404WhenAccountNotFound() {
        var record = new LifecycleDeactivationRecord(ACCOUNT_ID, null, START, "REASON", "SUBREASON", "comment");
        when(accountRepository.existsById(ACCOUNT_ID)).thenReturn(false);

        ApiException ex = assertThrows(ApiException.class, () -> lifecycleService.deactivate(userPrincipal, record));

        assertEquals(404, ex.getStatusCode());
        assertEquals("error.account.not_found", ex.getError().key());
        verify(lifecycleRepository, never()).saveAndFlush(any());
    }

    @Test
    @DisplayName("deactivate should propagate the exception thrown by the deactivation validator")
    void testDeactivate_shouldPropagateValidatorFailure() {
        var existing = new Lifecycle();
        var record = new LifecycleDeactivationRecord(ACCOUNT_ID, null, START, "REASON", "SUBREASON", "comment");
        when(accountRepository.existsById(ACCOUNT_ID)).thenReturn(true);
        when(lifecycleRepository.findByAccountId(ACCOUNT_ID)).thenReturn(Optional.of(existing));
        doThrow(new ApiException(HttpStatus.BAD_REQUEST.value(),
            I18nMessage.of("error.account.status.deactivation_in_past", Map.of("id", ACCOUNT_ID.toString()))))
            .when(accountDeactivationValidator).validate(existing, record, ACCOUNT_ID);

        ApiException ex = assertThrows(ApiException.class, () -> lifecycleService.deactivate(userPrincipal, record));

        assertEquals(400, ex.getStatusCode());
        assertEquals("error.account.status.deactivation_in_past", ex.getError().key());
        verify(lifecycleRepository, never()).saveAndFlush(any());
    }

    @Test
    @DisplayName("deactivate should set the validity end to deactivationAt, save and return the lifecycle")
    void testDeactivate_shouldApplyFieldsAndSave() {
        var existing = new Lifecycle();
        existing.setValidityPeriod(commonMapper.toRange(new PeriodRecord(START, null)));
        OffsetDateTime deactivationAt = START.plusYears(1);
        var record = new LifecycleDeactivationRecord(ACCOUNT_ID, null, deactivationAt, "REASON", "SUBREASON",
            "comment");
        givenAccountLifecycle(existing);

        Lifecycle result = lifecycleService.deactivate(userPrincipal, record);

        assertSame(existing, result);
        assertEquals(START, commonMapper.startOf(existing.getValidityPeriod()));
        assertEquals(deactivationAt, commonMapper.endOf(existing.getValidityPeriod()));
        assertEquals("REASON", existing.getDeactivationReason());
        assertEquals("SUBREASON", existing.getDeactivationSubreason());
        assertEquals("comment", existing.getDeactivationComment());
        assertEquals(ADMIN_ID, existing.getUpdatedBy());
        verify(accountDeactivationValidator).validate(existing, record, ACCOUNT_ID);

        var inOrder = inOrder(rlsInterceptor, accountRepository, lifecycleRepository);
        inOrder.verify(rlsInterceptor).securize(userPrincipal);
        inOrder.verify(accountRepository).existsById(ACCOUNT_ID);
        inOrder.verify(lifecycleRepository).saveAndFlush(existing);
    }

    @Test
    @DisplayName("activate should throw 400, before any query, when the request targets an organizational unit")
    void testActivate_shouldThrow400ForOrganizationalUnit() {
        var record = new LifecycleActivationRecord(null, OU_ID, START);

        ApiException ex = assertThrows(ApiException.class, () -> lifecycleService.activate(userPrincipal, record));

        assertEquals(400, ex.getStatusCode());
        assertEquals("error.lifecycle.account_only", ex.getError().key());
        assertEquals("activate", ex.getError().context().get("action"));
        verifyNoInteractions(organizationalUnitRepository, lifecycleRepository);
    }

    @Test
    @DisplayName("activate should throw 400, before any query, when the activation date of an account is missing")
    void testActivate_shouldThrow400WhenActivationAtMissing() {
        var record = new LifecycleActivationRecord(ACCOUNT_ID, null, null);

        ApiException ex = assertThrows(ApiException.class, () -> lifecycleService.activate(userPrincipal, record));

        assertEquals(400, ex.getStatusCode());
        assertEquals("error.lifecycle.field_required", ex.getError().key());
        assertEquals("activationAt", ex.getError().context().get("field"));
        verifyNoInteractions(accountRepository, lifecycleRepository);
    }

    @Test
    @DisplayName("activate should throw 404 when the account has no lifecycle, without invoking the validator")
    void testActivate_shouldThrow404WhenLifecycleNotFound() {
        var record = new LifecycleActivationRecord(ACCOUNT_ID, null, OffsetDateTime.now());
        when(accountRepository.existsById(ACCOUNT_ID)).thenReturn(true);
        when(lifecycleRepository.findByAccountId(ACCOUNT_ID)).thenReturn(Optional.empty());

        ApiException ex = assertThrows(ApiException.class, () -> lifecycleService.activate(userPrincipal, record));

        assertEquals(404, ex.getStatusCode());
        assertEquals("error.account.status.not_found", ex.getError().key());
        verify(accountActivationValidator, never()).validate(any(), any(), any());
    }

    @Test
    @DisplayName("activate should propagate the exception thrown by the activation validator")
    void testActivate_shouldPropagateValidatorFailure() {
        var existing = new Lifecycle();
        var record = new LifecycleActivationRecord(ACCOUNT_ID, null, OffsetDateTime.now());
        when(accountRepository.existsById(ACCOUNT_ID)).thenReturn(true);
        when(lifecycleRepository.findByAccountId(ACCOUNT_ID)).thenReturn(Optional.of(existing));
        doThrow(new ApiException(HttpStatus.BAD_REQUEST.value(),
            I18nMessage.of("error.account.status.activation.already_activated", Map.of("id", ACCOUNT_ID.toString()))))
            .when(accountActivationValidator).validate(existing, record, ACCOUNT_ID);

        ApiException ex = assertThrows(ApiException.class, () -> lifecycleService.activate(userPrincipal, record));

        assertEquals(400, ex.getStatusCode());
        assertEquals("error.account.status.activation.already_activated", ex.getError().key());
        verify(lifecycleRepository, never()).saveAndFlush(any());
    }

    @Test
    @DisplayName("activate should set activationAt, save and return the lifecycle")
    void testActivate_shouldSetActivationAtAndSave() {
        var existing = new Lifecycle();
        OffsetDateTime activationAt = OffsetDateTime.now().minusHours(1);
        var record = new LifecycleActivationRecord(ACCOUNT_ID, null, activationAt);
        givenAccountLifecycle(existing);

        Lifecycle result = lifecycleService.activate(userPrincipal, record);

        assertSame(existing, result);
        assertEquals(activationAt, existing.getActivationAt());
        assertEquals(ADMIN_ID, existing.getUpdatedBy());
        verify(accountActivationValidator).validate(existing, record, ACCOUNT_ID);

        var inOrder = inOrder(rlsInterceptor, accountRepository, lifecycleRepository);
        inOrder.verify(rlsInterceptor).securize(userPrincipal);
        inOrder.verify(accountRepository).existsById(ACCOUNT_ID);
        inOrder.verify(lifecycleRepository).saveAndFlush(existing);
    }

    @Test
    @DisplayName("scheduleActivation should throw 400, before any query, when the request targets an organizational "
        + "unit")
    void testScheduleActivation_shouldThrow400ForOrganizationalUnit() {
        var record = new LifecycleValidityRecord(null, OU_ID, START);

        ApiException ex = assertThrows(ApiException.class,
            () -> lifecycleService.scheduleActivation(userPrincipal, record));

        assertEquals(400, ex.getStatusCode());
        assertEquals("error.lifecycle.account_only", ex.getError().key());
        assertEquals("schedule-activation", ex.getError().context().get("action"));
        verifyNoInteractions(organizationalUnitRepository, lifecycleRepository);
    }

    @Test
    @DisplayName("scheduleActivation should throw 400, before any query, when the validity start of an account is "
        + "missing")
    void testScheduleActivation_shouldThrow400WhenValidityStartMissing() {
        var record = new LifecycleValidityRecord(ACCOUNT_ID, null, null);

        ApiException ex = assertThrows(ApiException.class,
            () -> lifecycleService.scheduleActivation(userPrincipal, record));

        assertEquals(400, ex.getStatusCode());
        assertEquals("error.lifecycle.field_required", ex.getError().key());
        assertEquals("validityStart", ex.getError().context().get("field"));
        verifyNoInteractions(accountRepository, lifecycleRepository);
    }

    @Test
    @DisplayName("scheduleActivation should throw 404 when the account is not found")
    void testScheduleActivation_shouldThrow404WhenAccountNotFound() {
        var record = new LifecycleValidityRecord(ACCOUNT_ID, null, START);
        when(accountRepository.existsById(ACCOUNT_ID)).thenReturn(false);

        ApiException ex = assertThrows(ApiException.class,
            () -> lifecycleService.scheduleActivation(userPrincipal, record));

        assertEquals(404, ex.getStatusCode());
        assertEquals("error.account.not_found", ex.getError().key());
        verify(lifecycleRepository, never()).saveAndFlush(any());
    }

    @Test
    @DisplayName("scheduleActivation should propagate the exception thrown by the validity validator")
    void testScheduleActivation_shouldPropagateValidatorFailure() {
        var existing = new Lifecycle();
        var record = new LifecycleValidityRecord(ACCOUNT_ID, null, START);
        when(accountRepository.existsById(ACCOUNT_ID)).thenReturn(true);
        when(lifecycleRepository.findByAccountId(ACCOUNT_ID)).thenReturn(Optional.of(existing));
        doThrow(new ApiException(HttpStatus.BAD_REQUEST.value(),
            I18nMessage.of("error.account.status.validity_start_locked", Map.of("id", ACCOUNT_ID.toString()))))
            .when(accountValidityValidator).validate(existing, record, ACCOUNT_ID);

        ApiException ex = assertThrows(ApiException.class,
            () -> lifecycleService.scheduleActivation(userPrincipal, record));

        assertEquals(400, ex.getStatusCode());
        assertEquals("error.account.status.validity_start_locked", ex.getError().key());
        verify(lifecycleRepository, never()).saveAndFlush(any());
    }

    @Test
    @DisplayName("scheduleActivation should set the validity start, preserve the end, save and return the lifecycle")
    void testScheduleActivation_shouldApplyFieldsAndSave() {
        var existing = new Lifecycle();
        OffsetDateTime existingEnd = START.plusYears(2);
        existing.setValidityPeriod(commonMapper.toRange(new PeriodRecord(START, existingEnd)));
        OffsetDateTime newStart = START.plusDays(10);
        var record = new LifecycleValidityRecord(ACCOUNT_ID, null, newStart);
        givenAccountLifecycle(existing);

        Lifecycle result = lifecycleService.scheduleActivation(userPrincipal, record);

        assertSame(existing, result);
        assertEquals(newStart, commonMapper.startOf(existing.getValidityPeriod()));
        assertEquals(existingEnd, commonMapper.endOf(existing.getValidityPeriod()));
        assertEquals(ADMIN_ID, existing.getUpdatedBy());
        verify(accountValidityValidator).validate(existing, record, ACCOUNT_ID);

        var inOrder = inOrder(rlsInterceptor, accountRepository, lifecycleRepository);
        inOrder.verify(rlsInterceptor).securize(userPrincipal);
        inOrder.verify(accountRepository).existsById(ACCOUNT_ID);
        inOrder.verify(lifecycleRepository).saveAndFlush(existing);
    }
}
