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

import io.github.linagora.linid.im.api.model.application.ApplicationMapper;
import io.github.linagora.linid.im.api.model.application.ApplicationRecord;
import io.github.linagora.linid.im.api.model.user.UserPrincipal;
import io.github.linagora.linid.im.api.persistence.interceptor.RlsInterceptor;
import io.github.linagora.linid.im.api.persistence.model.Application;
import io.github.linagora.linid.im.api.persistence.model.ApplicationRule;
import io.github.linagora.linid.im.api.persistence.model.ApplicationView;
import io.github.linagora.linid.im.api.persistence.model.ApplicationViewQueryFilterDto;
import io.github.linagora.linid.im.api.persistence.repository.ApplicationRepository;
import io.github.linagora.linid.im.api.persistence.repository.ApplicationRuleRepository;
import io.github.linagora.linid.im.api.persistence.repository.ApplicationViewRepository;
import io.github.linagora.linid.im.api.service.validation.ApplicationScopesValidator;
import io.github.linagora.linid.im.api.service.validation.SystemApplicationValidator;
import io.github.linagora.linid.im.corelib.exception.ApiException;
import io.github.linagora.linid.im.corelib.i18n.I18nMessage;
import org.hibernate.exception.ConstraintViolationException;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.Arguments;
import org.junit.jupiter.params.provider.CsvSource;
import org.junit.jupiter.params.provider.MethodSource;
import org.mockito.ArgumentCaptor;
import org.mockito.ArgumentMatchers;
import org.mockito.InOrder;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.data.domain.PageImpl;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.domain.Specification;

import java.sql.SQLException;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.stream.Stream;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
@DisplayName("Test class: ApplicationServiceImpl")
class ApplicationServiceImplTest {

    /**
     * Input of the claims checksum for the scopes [openid] and the claims template {}.
     */
    private static final String OPENID_CLAIMS = "openid\n---\n{}";

    @Mock
    private ApplicationRepository applicationRepository;

    @Mock
    private ApplicationViewRepository applicationViewRepository;

    @Mock
    private ApplicationMapper mapper;

    @Mock
    private ApplicationRuleRepository applicationRuleRepository;

    @Mock
    private OpaService opaService;

    @Mock
    private ChecksumService checksumService;

    @Mock
    private SystemApplicationValidator systemApplicationValidator;

    @Mock
    private ApplicationScopesValidator applicationScopesValidator;


    @Mock
    private RlsInterceptor rlsInterceptor;

    @InjectMocks
    private ApplicationServiceImpl service;

    private UserPrincipal userPrincipal;

    private ApplicationRecord record;

    @BeforeEach
    void setUp() {
        userPrincipal = new UserPrincipal();
        userPrincipal.setId(UUID.randomUUID());
        userPrincipal.setEmail("admin@example.com");
        record = new ApplicationRecord("my-app", "My Application", "desc", "OIDC", List.of("openid"), "{}", "Security",
            Map.of());
    }

    @Test
    @DisplayName("create should persist the mapped application with the checksum of its claims template")
    void testCreate() {
        var mapped = Application.builder().code("my-app").build();
        when(applicationRepository.findByCode("my-app")).thenReturn(Optional.empty());
        when(mapper.toEntity(record, userPrincipal)).thenReturn(mapped);
        when(checksumService.compute(OPENID_CLAIMS)).thenReturn("template-checksum");
        when(applicationRepository.saveAndFlush(any())).thenAnswer(invocation -> invocation.getArgument(0));

        var result = service.create(userPrincipal, record);

        var captor = ArgumentCaptor.forClass(Application.class);
        verify(applicationRepository).saveAndFlush(captor.capture());

        // The mapped entity must be the one persisted, with the checksum of its claims template set.
        assertSame(mapped, captor.getValue());
        assertSame(mapped, result);
        assertEquals("template-checksum", mapped.getClaimsTemplateChecksum());

        var inOrder = inOrder(rlsInterceptor, applicationRepository);
        inOrder.verify(rlsInterceptor).securize(userPrincipal);
        inOrder.verify(applicationRepository).findByCode("my-app");
    }

    @Test
    @DisplayName("create should throw when the code already exists")
    void testCreate_shouldThrowOnDuplicateCode() {
        when(applicationRepository.findByCode("my-app")).thenReturn(Optional.of(new Application()));

        var exception = assertThrows(ApiException.class, () -> service.create(userPrincipal, record));
        assertEquals(400, exception.getStatusCode());
        assertEquals("error.application.code.already_exists", exception.getError().key());
        verify(applicationRepository, never()).saveAndFlush(any());
    }

    @Test
    @DisplayName("create should throw 400 when the code is used by an application that the caller cannot read")
    void testCreate_shouldThrow400WhenUniqueConstraintIsViolated() {
        when(applicationRepository.findByCode("my-app")).thenReturn(Optional.empty());
        when(mapper.toEntity(record, userPrincipal)).thenReturn(Application.builder().code("my-app").build());
        when(checksumService.compute(OPENID_CLAIMS)).thenReturn("template-checksum");
        doThrow(new DataIntegrityViolationException("duplicate",
            new SQLException("duplicate key value violates unique constraint \"applications_code_key\"", "23505")))
            .when(applicationRepository).saveAndFlush(any());

        var exception = assertThrows(ApiException.class, () -> service.create(userPrincipal, record));

        assertEquals(400, exception.getStatusCode());
        assertEquals("error.application.code.already_exists", exception.getError().key());
    }

    @Test
    @DisplayName("create should rethrow a data integrity violation that is not a unique violation")
    void testCreate_shouldRethrowViolationThatIsNotUnique() {
        var violation = new DataIntegrityViolationException("check",
            new SQLException("new row violates check constraint", "23514"));
        when(applicationRepository.findByCode("my-app")).thenReturn(Optional.empty());
        when(mapper.toEntity(record, userPrincipal)).thenReturn(Application.builder().code("my-app").build());
        when(checksumService.compute(OPENID_CLAIMS)).thenReturn("template-checksum");
        doThrow(violation).when(applicationRepository).saveAndFlush(any());

        var exception = assertThrows(DataIntegrityViolationException.class,
            () -> service.create(userPrincipal, record));

        assertSame(violation, exception);
    }

    @Test
    @DisplayName("findById should throw when the application does not exist")
    void testFindById_shouldThrowWhenAbsent() {
        var id = UUID.randomUUID();
        when(applicationRepository.findById(id)).thenReturn(Optional.empty());

        var exception = assertThrows(ApiException.class, () -> service.findById(userPrincipal, id));
        assertEquals(404, exception.getStatusCode());
        assertEquals("error.application.not_found", exception.getError().key());

        var inOrder = inOrder(rlsInterceptor, applicationRepository);
        inOrder.verify(rlsInterceptor).securize(userPrincipal);
        inOrder.verify(applicationRepository).findById(id);
    }

    @Test
    @DisplayName("existsById should return when the application exists")
    void testExistsById_shouldReturnWhenPresent() {
        var id = UUID.randomUUID();
        when(applicationRepository.existsById(id)).thenReturn(true);

        assertDoesNotThrow(() -> service.existsById(userPrincipal, id));

        var inOrder = inOrder(rlsInterceptor, applicationRepository);
        inOrder.verify(rlsInterceptor).securize(userPrincipal);
        inOrder.verify(applicationRepository).existsById(id);
    }

    @Test
    @DisplayName("existsById should throw when the application does not exist")
    void testExistsById_shouldThrowWhenAbsent() {
        var id = UUID.randomUUID();
        when(applicationRepository.existsById(id)).thenReturn(false);

        var exception = assertThrows(ApiException.class, () -> service.existsById(userPrincipal, id));
        assertEquals(404, exception.getStatusCode());
        assertEquals("error.application.not_found", exception.getError().key());
        assertEquals(Map.of("id", id.toString()), exception.getError().context());
    }

    @Test
    @DisplayName("ensureChangeable should check that the application exists, then lock it for update")
    void testEnsureChangeable_shouldLockTheApplicationForUpdate() {
        var id = UUID.randomUUID();
        when(applicationRepository.existsById(id)).thenReturn(true);
        when(applicationRepository.findForUpdateById(id)).thenReturn(Optional.of(new Application()));

        assertDoesNotThrow(() -> service.ensureChangeable(userPrincipal, id));

        var inOrder = inOrder(rlsInterceptor, applicationRepository);
        inOrder.verify(rlsInterceptor, times(2)).securize(userPrincipal);
        inOrder.verify(applicationRepository).existsById(id);
        inOrder.verify(applicationRepository).findForUpdateById(id);
    }

    @Test
    @DisplayName("ensureChangeable should throw 404 without locking when the caller cannot read the application")
    void testEnsureChangeable_shouldThrow404WhenApplicationNotReadable() {
        var id = UUID.randomUUID();
        when(applicationRepository.existsById(id)).thenReturn(false);

        var exception = assertThrows(ApiException.class, () -> service.ensureChangeable(userPrincipal, id));

        assertEquals(404, exception.getStatusCode());
        assertEquals("error.application.not_found", exception.getError().key());
        verify(applicationRepository, never()).findForUpdateById(any());
    }

    @Test
    @DisplayName("ensureChangeable should throw 403 when the caller can read the application but not change it")
    void testEnsureChangeable_shouldThrow403WhenApplicationNotChangeable() {
        var id = UUID.randomUUID();
        when(applicationRepository.existsById(id)).thenReturn(true);
        when(applicationRepository.findForUpdateById(id)).thenReturn(Optional.empty());

        var exception = assertThrows(ApiException.class, () -> service.ensureChangeable(userPrincipal, id));

        assertEquals(403, exception.getStatusCode());
        assertEquals("error.access.denied", exception.getError().key());
    }

    @Test
    @DisplayName("findViewById should throw when the application does not exist")
    void testFindViewById_shouldThrowWhenAbsent() {
        var id = UUID.randomUUID();
        when(applicationViewRepository.findById(id)).thenReturn(Optional.empty());

        var exception = assertThrows(ApiException.class, () -> service.findViewById(userPrincipal, id));
        assertEquals(404, exception.getStatusCode());
        assertEquals("error.application.not_found", exception.getError().key());

        var inOrder = inOrder(rlsInterceptor, applicationViewRepository);
        inOrder.verify(rlsInterceptor).securize(userPrincipal);
        inOrder.verify(applicationViewRepository).findById(id);
    }

    @Test
    @DisplayName("findAll should query the view repository with a specification")
    void testFindAll() {
        when(applicationViewRepository.findAll(any(Specification.class), any(Pageable.class)))
            .thenReturn(new PageImpl<>(List.of(new ApplicationView())));

        var page = service.findAll(userPrincipal, new ApplicationViewQueryFilterDto(), Pageable.unpaged());

        assertEquals(1, page.getTotalElements());

        var inOrder = inOrder(rlsInterceptor, applicationViewRepository);
        inOrder.verify(rlsInterceptor).securize(userPrincipal);
        inOrder.verify(applicationViewRepository).findAll(any(Specification.class), any(Pageable.class));
    }

    @Test
    @DisplayName("update should apply record fields, recompute the claims template checksum, leave "
        + "externally-managed fields untouched and persist the same entity")
    void testUpdate() {
        var id = UUID.randomUUID();
        var existing = Application.builder()
            .id(id)
            .code("old-code")
            .claimsTemplate("{ \"sub\": \"id\" }")
            .claimsTemplateChecksum("existing-template-checksum")
            .script("existing-script")
            .scriptChecksum("existing-checksum")
            .deployedAt(OffsetDateTime.of(2026, 1, 1, 0, 0, 0, 0, ZoneOffset.UTC))
            .configuration("existing-config")
            .build();
        when(applicationRepository.findById(id)).thenReturn(Optional.of(existing));
        when(applicationRepository.findAll(any(Specification.class))).thenReturn(List.of());
        when(checksumService.compute(OPENID_CLAIMS)).thenReturn("new-template-checksum");
        when(applicationRepository.saveAndFlush(any())).thenAnswer(invocation -> invocation.getArgument(0));

        var result = service.update(userPrincipal, id, record);

        var captor = ArgumentCaptor.forClass(Application.class);
        verify(applicationRepository).saveAndFlush(captor.capture());
        var saved = captor.getValue();

        // The persisted entity must be the loaded one, with every record field propagated.
        assertSame(existing, saved);
        assertSame(saved, result);
        assertEquals(id, saved.getId());
        assertEquals("my-app", saved.getCode());
        assertEquals("My Application", saved.getName());
        assertEquals("desc", saved.getDescription());
        assertEquals("OIDC", saved.getType());
        assertEquals("{}", saved.getClaimsTemplate());
        assertEquals("new-template-checksum", saved.getClaimsTemplateChecksum());
        assertEquals("Security", saved.getDomain());
        assertEquals(userPrincipal.getId(), saved.getUpdatedBy());
        // The script, checksum, deployedAt and configuration are managed by a separate process
        // and must be left untouched.
        assertEquals("existing-script", saved.getScript());
        assertEquals("existing-checksum", saved.getScriptChecksum());
        assertEquals(OffsetDateTime.of(2026, 1, 1, 0, 0, 0, 0, ZoneOffset.UTC), saved.getDeployedAt());
        assertEquals("existing-config", saved.getConfiguration());

        var inOrder = inOrder(rlsInterceptor, applicationRepository);
        inOrder.verify(rlsInterceptor, times(2)).securize(userPrincipal);
        inOrder.verify(applicationRepository).findById(id);
    }

    @Test
    @DisplayName("update should keep the claims template checksum when the template is unchanged")
    void testUpdate_shouldKeepClaimsTemplateChecksumWhenTemplateUnchanged() {
        var id = UUID.randomUUID();
        var existing = Application.builder()
            .id(id)
            .code("my-app")
            .claimsTemplate("{}")
            .claimsTemplateChecksum("kept-checksum")
            .build();
        when(applicationRepository.findById(id)).thenReturn(Optional.of(existing));
        when(applicationRepository.findAll(any(Specification.class))).thenReturn(List.of());
        when(checksumService.compute(OPENID_CLAIMS)).thenReturn("kept-checksum");
        when(applicationRepository.saveAndFlush(any())).thenAnswer(invocation -> invocation.getArgument(0));

        var result = service.update(userPrincipal, id, record);

        // The template is unchanged: its checksum is the stored one, which must be kept.
        assertEquals("kept-checksum", result.getClaimsTemplateChecksum());
    }

    @Test
    @DisplayName("update should throw when another application already uses the code")
    void testUpdate_shouldThrowOnDuplicateCode() {
        var id = UUID.randomUUID();
        var existing = Application.builder().id(id).code("old-code").build();
        when(applicationRepository.findById(id)).thenReturn(Optional.of(existing));
        when(applicationRepository.findAll(any(Specification.class)))
            .thenReturn(List.of(new Application()));

        var exception = assertThrows(ApiException.class, () -> service.update(userPrincipal, id, record));
        assertEquals(400, exception.getStatusCode());
        assertEquals("error.application.code.already_exists", exception.getError().key());
        verify(applicationRepository, never()).saveAndFlush(any());
    }

    @Test
    @DisplayName("update should throw 400 when the code is used by an application that the caller cannot read")
    void testUpdate_shouldThrow400WhenUniqueConstraintIsViolated() {
        var id = UUID.randomUUID();
        var existing = Application.builder().id(id).code("old-code").build();
        when(applicationRepository.findById(id)).thenReturn(Optional.of(existing));
        when(applicationRepository.findAll(any(Specification.class))).thenReturn(List.of());
        when(checksumService.compute(OPENID_CLAIMS)).thenReturn("template-checksum");
        doThrow(new DataIntegrityViolationException("duplicate",
            new SQLException("duplicate key value violates unique constraint \"applications_code_key\"", "23505")))
            .when(applicationRepository).saveAndFlush(any());

        var exception = assertThrows(ApiException.class, () -> service.update(userPrincipal, id, record));

        assertEquals(400, exception.getStatusCode());
        assertEquals("error.application.code.already_exists", exception.getError().key());
    }

    @Test
    @DisplayName("update should rethrow a data integrity violation that is not a unique violation")
    void testUpdate_shouldRethrowViolationThatIsNotUnique() {
        var id = UUID.randomUUID();
        var existing = Application.builder().id(id).code("old-code").build();
        var violation = new DataIntegrityViolationException("check",
            new SQLException("new row violates check constraint", "23514"));
        when(applicationRepository.findById(id)).thenReturn(Optional.of(existing));
        when(applicationRepository.findAll(any(Specification.class))).thenReturn(List.of());
        when(checksumService.compute(OPENID_CLAIMS)).thenReturn("template-checksum");
        doThrow(violation).when(applicationRepository).saveAndFlush(any());

        var exception = assertThrows(DataIntegrityViolationException.class,
            () -> service.update(userPrincipal, id, record));

        assertSame(violation, exception);
    }

    @Test
    @DisplayName("deleteById should delete an existing application")
    void testDeleteById() {
        var id = UUID.randomUUID();
        var existing = Application.builder().id(id).code("my-app").build();
        when(applicationRepository.findById(id)).thenReturn(Optional.of(existing));

        service.deleteById(userPrincipal, id);

        var captor = ArgumentCaptor.forClass(Application.class);
        verify(applicationRepository).delete(captor.capture());
        assertSame(existing, captor.getValue());

        var inOrder = inOrder(rlsInterceptor, applicationRepository);
        inOrder.verify(rlsInterceptor, times(2)).securize(userPrincipal);
        inOrder.verify(applicationRepository).findById(id);
    }

    @Test
    @DisplayName("deleteById should throw when the application does not exist")
    void testDeleteById_shouldThrowWhenAbsent() {
        var id = UUID.randomUUID();
        when(applicationRepository.findById(id)).thenReturn(Optional.empty());

        var exception = assertThrows(ApiException.class, () -> service.deleteById(userPrincipal, id));
        assertEquals(404, exception.getStatusCode());
        assertEquals("error.application.not_found", exception.getError().key());
        verify(applicationRepository, never()).delete(any(Application.class));
    }

    @Test
    @DisplayName("update should not persist anything when the application is system-reserved")
    void testUpdate_shouldNotPersistWhenSystemReserved() {
        var id = UUID.randomUUID();
        var existing = Application.builder().id(id).code("LINID").build();
        when(applicationRepository.findById(id)).thenReturn(Optional.of(existing));
        doThrow(new ApiException(400, I18nMessage.of("error.application.system_reserved")))
            .when(systemApplicationValidator).ensureApplicationIsMutable(existing);

        var exception = assertThrows(ApiException.class, () -> service.update(userPrincipal, id, record));

        assertEquals(400, exception.getStatusCode());
        assertEquals("error.application.system_reserved", exception.getError().key());
        // The guard runs before the code uniqueness check, so nothing must be looked up nor persisted.
        verify(applicationRepository, never()).findAll(any(Specification.class));
        verify(applicationRepository, never()).saveAndFlush(any());
    }

    @Test
    @DisplayName("deleteById should not delete anything when the application is system-reserved")
    void testDeleteById_shouldNotDeleteWhenSystemReserved() {
        var id = UUID.randomUUID();
        var existing = Application.builder().id(id).code("LINID").build();
        when(applicationRepository.findById(id)).thenReturn(Optional.of(existing));
        doThrow(new ApiException(400, I18nMessage.of("error.application.system_reserved")))
            .when(systemApplicationValidator).ensureApplicationIsMutable(existing);

        var exception = assertThrows(ApiException.class, () -> service.deleteById(userPrincipal, id));

        assertEquals(400, exception.getStatusCode());
        assertEquals("error.application.system_reserved", exception.getError().key());
        verify(applicationRepository, never()).delete(any(Application.class));
    }

    @Test
    @DisplayName("regeneratePolicy should generate the script, store checksum and reset the deployment date")
    void testRegeneratePolicy() {
        var id = UUID.randomUUID();
        var application = Application.builder().id(id).code("payroll").build();
        List<ApplicationRule> activeRules = List.of(ApplicationRule.builder().code("R1").priority(1).build());
        when(applicationRepository.findById(id)).thenReturn(Optional.of(application));
        when(applicationRuleRepository.findByApplicationIdAndDisabledFalseOrderByPriorityAsc(id))
            .thenReturn(activeRules);
        when(opaService.generate(application, activeRules)).thenReturn("rendered-policy");
        when(checksumService.compute("rendered-policy")).thenReturn("policy-checksum");
        when(applicationRepository.updatePolicy(id, "rendered-policy", "policy-checksum")).thenReturn(1);

        service.regeneratePolicy(userPrincipal, id);

        // updatePolicy resets deployedAt to null inside the repository so the scheduler redeploys.
        verify(applicationRepository).updatePolicy(id, "rendered-policy", "policy-checksum");
        verify(applicationRepository, never()).existsById(any());

        var inOrder = inOrder(rlsInterceptor, applicationRepository);
        inOrder.verify(rlsInterceptor).securize(userPrincipal);
        inOrder.verify(applicationRepository).findById(id);
    }

    @Test
    @DisplayName("regeneratePolicy should not update the application when the generated script is unchanged")
    void testRegeneratePolicy_shouldSkipWhenScriptUnchanged() {
        var id = UUID.randomUUID();
        var application = Application.builder().id(id).code("payroll").scriptChecksum("same-checksum").build();
        List<ApplicationRule> activeRules = List.of(ApplicationRule.builder().code("R1").priority(1).build());
        when(applicationRepository.findById(id)).thenReturn(Optional.of(application));
        when(applicationRuleRepository.findByApplicationIdAndDisabledFalseOrderByPriorityAsc(id))
            .thenReturn(activeRules);
        when(opaService.generate(application, activeRules)).thenReturn("rendered-policy");
        when(checksumService.compute("rendered-policy")).thenReturn("same-checksum");

        service.regeneratePolicy(userPrincipal, id);

        // The checksum is unchanged: the policy must not be updated nor the deployment status reset.
        verify(applicationRepository, never()).updatePolicy(any(), any(), any());
    }

    @Test
    @DisplayName("regeneratePolicy should throw 403 when the policies forbid the caller to change the application")
    void testRegeneratePolicy_shouldThrow403WhenUpdateForbidden() {
        var id = UUID.randomUUID();
        var application = Application.builder().id(id).code("payroll").build();
        when(applicationRepository.findById(id)).thenReturn(Optional.of(application));
        when(applicationRuleRepository.findByApplicationIdAndDisabledFalseOrderByPriorityAsc(id)).thenReturn(List.of());
        when(opaService.generate(application, List.of())).thenReturn("rendered-policy");
        when(checksumService.compute("rendered-policy")).thenReturn("policy-checksum");
        // The update matches no row while the application is still there: a policy forbids it.
        when(applicationRepository.updatePolicy(id, "rendered-policy", "policy-checksum")).thenReturn(0);
        when(applicationRepository.existsById(id)).thenReturn(true);

        var exception = assertThrows(ApiException.class, () -> service.regeneratePolicy(userPrincipal, id));

        assertEquals(403, exception.getStatusCode());
        assertEquals("error.access.denied", exception.getError().key());
    }

    @Test
    @DisplayName("regeneratePolicy should throw 404 when a concurrent request deleted the application")
    void testRegeneratePolicy_shouldThrow404WhenApplicationDeletedConcurrently() {
        var id = UUID.randomUUID();
        var application = Application.builder().id(id).code("payroll").build();
        when(applicationRepository.findById(id)).thenReturn(Optional.of(application));
        when(applicationRuleRepository.findByApplicationIdAndDisabledFalseOrderByPriorityAsc(id)).thenReturn(List.of());
        when(opaService.generate(application, List.of())).thenReturn("rendered-policy");
        when(checksumService.compute("rendered-policy")).thenReturn("policy-checksum");
        // The lookup finds the application, but a concurrent request deletes it first: the update matches no row.
        when(applicationRepository.updatePolicy(id, "rendered-policy", "policy-checksum")).thenReturn(0);
        when(applicationRepository.existsById(id)).thenReturn(false);

        var exception = assertThrows(ApiException.class, () -> service.regeneratePolicy(userPrincipal, id));

        assertEquals(404, exception.getStatusCode());
        assertEquals("error.application.not_found", exception.getError().key());
    }

    @Test
    @DisplayName("regeneratePolicy should throw when the application does not exist")
    void testRegeneratePolicy_shouldThrowWhenApplicationAbsent() {
        var id = UUID.randomUUID();
        when(applicationRepository.findById(id)).thenReturn(Optional.empty());

        var exception = assertThrows(ApiException.class, () -> service.regeneratePolicy(userPrincipal, id));

        assertEquals(404, exception.getStatusCode());
        assertEquals("error.application.not_found", exception.getError().key());
        verify(applicationRepository, never()).save(any());
    }

    @Test
    @DisplayName("update should keep the stored extra parameters when the record omits them")
    void testUpdate_shouldKeepExtraParametersWhenOmitted() {
        var id = UUID.randomUUID();
        var withoutExtraParameters = new ApplicationRecord("my-app", "My Application", "desc", "OIDC",
            List.of("openid"), "{}", "Security", null);
        var existing = Application.builder().id(id).code("my-app").extraParameters(Map.of("team", "core")).build();
        when(applicationRepository.findById(id)).thenReturn(Optional.of(existing));
        when(applicationRepository.findAll(any(Specification.class))).thenReturn(List.of());
        when(checksumService.compute(OPENID_CLAIMS)).thenReturn("template-checksum");
        when(applicationRepository.saveAndFlush(any())).thenAnswer(invocation -> invocation.getArgument(0));

        var result = service.update(userPrincipal, id, withoutExtraParameters);

        assertEquals(Map.of("team", "core"), result.getExtraParameters());
    }

    @Test
    @DisplayName("update should replace the stored extra parameters when the record provides them")
    void testUpdate_shouldOverrideExtraParametersWhenProvided() {
        var id = UUID.randomUUID();
        var withExtraParameters = new ApplicationRecord("my-app", "My Application", "desc", "OIDC",
            List.of("openid"), "{}", "Security", Map.of("team", "platform"));
        var existing = Application.builder().id(id).code("my-app").extraParameters(Map.of("team", "core")).build();
        when(applicationRepository.findById(id)).thenReturn(Optional.of(existing));
        when(applicationRepository.findAll(any(Specification.class))).thenReturn(List.of());
        when(checksumService.compute(OPENID_CLAIMS)).thenReturn("template-checksum");
        when(applicationRepository.saveAndFlush(any())).thenAnswer(invocation -> invocation.getArgument(0));

        var result = service.update(userPrincipal, id, withExtraParameters);

        assertEquals(Map.of("team", "platform"), result.getExtraParameters());
    }

    @Test
    @DisplayName("create should give the scopes [openid] and the claims template {} when the record omits them")
    void testCreate_defaults() {
        var omitted = new ApplicationRecord("my-app", "My Application", null, "OIDC", null, null, null, null);
        var mapped = Application.builder().code("my-app").build();
        when(applicationRepository.findByCode("my-app")).thenReturn(Optional.empty());
        when(mapper.toEntity(omitted, userPrincipal)).thenReturn(mapped);
        when(checksumService.compute(OPENID_CLAIMS)).thenReturn("default-checksum");
        when(applicationRepository.saveAndFlush(any())).thenAnswer(invocation -> invocation.getArgument(0));

        var result = service.create(userPrincipal, omitted);

        assertEquals(List.of("openid"), result.getScopes());
        assertEquals("{}", result.getClaimsTemplate());
        assertEquals("default-checksum", result.getClaimsTemplateChecksum());
        verifyNoInteractions(applicationScopesValidator);
    }

    @ParameterizedTest
    @CsvSource(value = {"''", "'  '", "'\n'"})
    @DisplayName("create should store a blank claims template as {}")
    void testCreate_blankTemplate(final String template) {
        var blank = new ApplicationRecord("my-app", "My Application", null, "OIDC", List.of("openid"), template, null,
            null);
        var mapped = Application.builder().code("my-app").build();
        when(applicationRepository.findByCode("my-app")).thenReturn(Optional.empty());
        when(mapper.toEntity(blank, userPrincipal)).thenReturn(mapped);
        when(checksumService.compute(OPENID_CLAIMS)).thenReturn("blank-checksum");
        when(applicationRepository.saveAndFlush(any())).thenAnswer(invocation -> invocation.getArgument(0));

        var result = service.create(userPrincipal, blank);

        assertEquals("{}", result.getClaimsTemplate());
        assertEquals("blank-checksum", result.getClaimsTemplateChecksum());
    }

    @Test
    @DisplayName("create should validate the scopes, store them and compute the checksum from the scopes and the "
        + "claims template")
    void testCreate_withScopes() {
        var scopes = List.of("openid", "email");
        var withScopes = new ApplicationRecord("my-app", "My Application", null, "OIDC", scopes,
            "{ \"team\": \"core\" }", null, null);
        var mapped = Application.builder().code("my-app").build();
        when(applicationRepository.findByCode("my-app")).thenReturn(Optional.empty());
        when(mapper.toEntity(withScopes, userPrincipal)).thenReturn(mapped);
        when(checksumService.compute("openid\nemail\n---\n{ \"team\": \"core\" }")).thenReturn("scopes-checksum");
        when(applicationRepository.saveAndFlush(any())).thenAnswer(invocation -> invocation.getArgument(0));

        var result = service.create(userPrincipal, withScopes);

        verify(applicationScopesValidator).validate(scopes);
        assertEquals(scopes, result.getScopes());
        assertEquals("{ \"team\": \"core\" }", result.getClaimsTemplate());
        assertEquals("scopes-checksum", result.getClaimsTemplateChecksum());
    }

    @Test
    @DisplayName("create should store the scopes in the standard order and compute the checksum from that order")
    void testCreate_scopesInStandardOrder() {
        var unordered = new ApplicationRecord("my-app", "My Application", null, "OIDC", List.of("email", "openid"),
            "{}", null, null);
        var mapped = Application.builder().code("my-app").build();
        when(applicationRepository.findByCode("my-app")).thenReturn(Optional.empty());
        when(mapper.toEntity(unordered, userPrincipal)).thenReturn(mapped);
        when(checksumService.compute("openid\nemail\n---\n{}")).thenReturn("ordered-checksum");
        when(applicationRepository.saveAndFlush(any())).thenAnswer(invocation -> invocation.getArgument(0));

        var result = service.create(userPrincipal, unordered);

        verify(applicationScopesValidator).validate(List.of("email", "openid"));
        assertEquals(List.of("openid", "email"), result.getScopes());
        assertEquals("ordered-checksum", result.getClaimsTemplateChecksum());
    }

    @ParameterizedTest
    @MethodSource("scopesWithoutOpenid")
    @DisplayName("create should add openid, first, to scopes that omit it, and compute the checksum with it")
    void testCreate_addsOpenid(final List<String> requested, final List<String> stored) {
        var withoutOpenid = new ApplicationRecord("my-app", "My Application", null, "OIDC", requested, "{}", null,
            null);
        var mapped = Application.builder().code("my-app").build();
        when(applicationRepository.findByCode("my-app")).thenReturn(Optional.empty());
        when(mapper.toEntity(withoutOpenid, userPrincipal)).thenReturn(mapped);
        when(checksumService.compute(String.join("\n", stored) + "\n---\n{}")).thenReturn("openid-checksum");
        when(applicationRepository.saveAndFlush(any())).thenAnswer(invocation -> invocation.getArgument(0));

        var result = service.create(userPrincipal, withoutOpenid);

        verify(applicationScopesValidator).validate(requested);
        assertEquals(stored, result.getScopes());
        assertEquals("openid-checksum", result.getClaimsTemplateChecksum());
    }

    static Stream<Arguments> scopesWithoutOpenid() {
        return Stream.of(
            Arguments.of(List.of(), List.of("openid")),
            Arguments.of(List.of("phone", "email"), List.of("openid", "email", "phone")));
    }

    @Test
    @DisplayName("update should keep openid, and the checksum, when the new scopes only omit openid")
    void testUpdate_keepsOpenid() {
        var id = UUID.randomUUID();
        var withoutOpenid = new ApplicationRecord("my-app", "My Application", null, "OIDC", List.of("profile"), "{}",
            null, null);
        var existing = Application.builder().id(id).code("my-app").scopes(List.of("openid", "profile"))
            .claimsTemplate("{}").claimsTemplateChecksum("same").build();
        when(applicationRepository.findById(id)).thenReturn(Optional.of(existing));
        when(applicationRepository.findAll(any(Specification.class))).thenReturn(List.of());
        when(checksumService.compute("openid\nprofile\n---\n{}")).thenReturn("same");
        when(applicationRepository.saveAndFlush(any())).thenAnswer(invocation -> invocation.getArgument(0));

        var result = service.update(userPrincipal, id, withoutOpenid);

        assertEquals(List.of("openid", "profile"), result.getScopes());
        assertEquals("same", result.getClaimsTemplateChecksum());
    }

    @Test
    @DisplayName("create should not persist an application whose scopes are refused")
    void testCreate_invalidScopes() {
        var invalid = new ApplicationRecord("my-app", "My Application", null, "OIDC", List.of("groups"), "{}", null,
            null);
        when(applicationRepository.findByCode("my-app")).thenReturn(Optional.empty());
        doThrow(new ApiException(400, I18nMessage.of("error.application.scope.invalid")))
            .when(applicationScopesValidator).validate(List.of("groups"));

        var exception = assertThrows(ApiException.class, () -> service.create(userPrincipal, invalid));

        assertEquals("error.application.scope.invalid", exception.getError().key());
        verify(applicationRepository, never()).saveAndFlush(any());
    }

    @Test
    @DisplayName("update should keep the stored scopes and claims template when the record omits them")
    void testUpdate_keepsOmittedScopesAndTemplate() {
        var id = UUID.randomUUID();
        var omitted = new ApplicationRecord("my-app", "My Application", null, "OIDC", null, null, null, null);
        var existing = Application.builder()
            .id(id)
            .code("my-app")
            .scopes(List.of("openid", "profile"))
            .claimsTemplate("{ \"team\": \"core\" }")
            .claimsTemplateChecksum("kept-checksum")
            .build();
        when(applicationRepository.findById(id)).thenReturn(Optional.of(existing));
        when(applicationRepository.findAll(any(Specification.class))).thenReturn(List.of());
        when(checksumService.compute("openid\nprofile\n---\n{ \"team\": \"core\" }")).thenReturn("kept-checksum");
        when(applicationRepository.saveAndFlush(any())).thenAnswer(invocation -> invocation.getArgument(0));

        var result = service.update(userPrincipal, id, omitted);

        assertEquals(List.of("openid", "profile"), result.getScopes());
        assertEquals("{ \"team\": \"core\" }", result.getClaimsTemplate());
        assertEquals("kept-checksum", result.getClaimsTemplateChecksum());
        verifyNoInteractions(applicationScopesValidator);
    }

    @Test
    @DisplayName("update should store a blank claims template as {}")
    void testUpdate_blankTemplate() {
        var id = UUID.randomUUID();
        var blank = new ApplicationRecord("my-app", "My Application", null, "OIDC", List.of("openid"), " ", null, null);
        var existing = Application.builder()
            .id(id)
            .code("my-app")
            .scopes(List.of("openid"))
            .claimsTemplate("{ \"team\": \"core\" }")
            .claimsTemplateChecksum("old-checksum")
            .build();
        when(applicationRepository.findById(id)).thenReturn(Optional.of(existing));
        when(applicationRepository.findAll(any(Specification.class))).thenReturn(List.of());
        when(checksumService.compute(OPENID_CLAIMS)).thenReturn("blank-checksum");
        when(applicationRepository.saveAndFlush(any())).thenAnswer(invocation -> invocation.getArgument(0));

        var result = service.update(userPrincipal, id, blank);

        assertEquals("{}", result.getClaimsTemplate());
        assertEquals("blank-checksum", result.getClaimsTemplateChecksum());
    }

    @Test
    @DisplayName("update should validate the new scopes and change the checksum when only the scopes change")
    void testUpdate_scopesOnlyChangeChecksum() {
        var id = UUID.randomUUID();
        var scopes = List.of("openid", "email");
        var withScopes = new ApplicationRecord("my-app", "My Application", null, "OIDC", scopes, "{}", null, null);
        var existing = Application.builder()
            .id(id)
            .code("my-app")
            .scopes(List.of("openid"))
            .claimsTemplate("{}")
            .claimsTemplateChecksum("old")
            .build();
        when(applicationRepository.findById(id)).thenReturn(Optional.of(existing));
        when(applicationRepository.findAll(any(Specification.class))).thenReturn(List.of());
        when(checksumService.compute("openid\nemail\n---\n{}")).thenReturn("new");
        when(applicationRepository.saveAndFlush(any())).thenAnswer(invocation -> invocation.getArgument(0));

        var result = service.update(userPrincipal, id, withScopes);

        verify(applicationScopesValidator).validate(scopes);
        assertEquals(scopes, result.getScopes());
        assertEquals("new", result.getClaimsTemplateChecksum());
    }

    @Test
    @DisplayName("update should keep the checksum when the same scopes are given in another order")
    void testUpdate_scopesInAnotherOrderKeepChecksum() {
        var id = UUID.randomUUID();
        var unordered = new ApplicationRecord("my-app", "My Application", null, "OIDC",
            List.of("profile", "openid"), "{}", null, null);
        var existing = Application.builder()
            .id(id)
            .code("my-app")
            .scopes(List.of("openid", "profile"))
            .claimsTemplate("{}")
            .claimsTemplateChecksum("same")
            .build();
        when(applicationRepository.findById(id)).thenReturn(Optional.of(existing));
        when(applicationRepository.findAll(any(Specification.class))).thenReturn(List.of());
        when(checksumService.compute("openid\nprofile\n---\n{}")).thenReturn("same");
        when(applicationRepository.saveAndFlush(any())).thenAnswer(invocation -> invocation.getArgument(0));

        var result = service.update(userPrincipal, id, unordered);

        assertEquals(List.of("openid", "profile"), result.getScopes());
        assertEquals("same", result.getClaimsTemplateChecksum());
    }

    @Test
    @DisplayName("update should not persist an application whose new scopes are refused")
    void testUpdate_invalidScopes() {
        var id = UUID.randomUUID();
        var invalid = new ApplicationRecord("my-app", "My Application", null, "OIDC", List.of("groups"), "{}", null,
            null);
        var existing = Application.builder().id(id).code("my-app").scopes(List.of("openid")).claimsTemplate("{}")
            .build();
        when(applicationRepository.findById(id)).thenReturn(Optional.of(existing));
        when(applicationRepository.findAll(any(Specification.class))).thenReturn(List.of());
        doThrow(new ApiException(400, I18nMessage.of("error.application.scope.invalid")))
            .when(applicationScopesValidator).validate(List.of("groups"));

        assertThrows(ApiException.class, () -> service.update(userPrincipal, id, invalid));

        verify(applicationRepository, never()).saveAndFlush(any());
        assertEquals(List.of("openid"), existing.getScopes());
    }
}
