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
import io.github.linagora.linid.im.api.model.organizationalunit.OrganizationalUnitAccountRecord;
import io.github.linagora.linid.im.api.model.organizationalunit.OrganizationalUnitAccountUpdateRecord;
import io.github.linagora.linid.im.api.model.organizationalunit.OrganizationalUnitManagerRecord;
import io.github.linagora.linid.im.api.model.organizationalunit.OrganizationalUnitMapper;
import io.github.linagora.linid.im.api.model.organizationalunit.OrganizationalUnitReactivationRecord;
import io.github.linagora.linid.im.api.model.organizationalunit.OrganizationalUnitRecord;
import io.github.linagora.linid.im.api.model.organizationalunit.OrganizationalUnitRelationMapper;
import io.github.linagora.linid.im.api.model.organizationalunit.OrganizationalUnitStatusMapperImpl;
import io.github.linagora.linid.im.api.model.organizationalunit.OrganizationalUnitSuspensionRecord;
import io.github.linagora.linid.im.api.model.user.UserPrincipal;
import io.github.linagora.linid.im.api.persistence.interceptor.RlsInterceptor;
import io.github.linagora.linid.im.api.persistence.model.OrganizationalUnit;
import io.github.linagora.linid.im.api.persistence.model.OrganizationalUnitAccount;
import io.github.linagora.linid.im.api.persistence.model.OrganizationalUnitAccountView;
import io.github.linagora.linid.im.api.persistence.model.OrganizationalUnitAccountViewQueryFilterDto;
import io.github.linagora.linid.im.api.persistence.model.OrganizationalUnitDistinctView;
import io.github.linagora.linid.im.api.persistence.model.OrganizationalUnitManager;
import io.github.linagora.linid.im.api.persistence.model.OrganizationalUnitManagerView;
import io.github.linagora.linid.im.api.persistence.model.OrganizationalUnitManagerViewQueryFilterDto;
import io.github.linagora.linid.im.api.persistence.model.OrganizationalUnitRelation;
import io.github.linagora.linid.im.api.persistence.model.OrganizationalUnitStatus;
import io.github.linagora.linid.im.api.persistence.model.OrganizationalUnitViewQueryFilterDto;
import io.github.linagora.linid.im.api.persistence.repository.OrganizationalUnitAccountRepository;
import io.github.linagora.linid.im.api.persistence.repository.OrganizationalUnitAccountViewRepository;
import io.github.linagora.linid.im.api.persistence.repository.OrganizationalUnitManagerRepository;
import io.github.linagora.linid.im.api.persistence.repository.OrganizationalUnitManagerViewRepository;
import io.github.linagora.linid.im.api.persistence.repository.OrganizationalUnitRelationRepository;
import io.github.linagora.linid.im.api.persistence.repository.OrganizationalUnitRepository;
import io.github.linagora.linid.im.api.persistence.repository.OrganizationalUnitStatusRepository;
import io.github.linagora.linid.im.api.persistence.repository.OrganizationalUnitDistinctViewRepository;
import io.github.linagora.linid.im.api.persistence.repository.RoleRepository;
import io.github.linagora.linid.im.api.service.validation.OrganizationalUnitReactivationValidator;
import io.github.linagora.linid.im.api.service.validation.OrganizationalUnitSuspensionValidator;
import io.github.linagora.linid.im.corelib.exception.ApiException;
import io.github.linagora.linid.im.corelib.i18n.I18nMessage;
import io.github.zorin95670.executor.SpringQueryExecutor;
import io.github.zorin95670.specification.SpringQueryFilterSpecification;
import io.hypersistence.utils.hibernate.type.range.Range;
import java.lang.reflect.Field;
import java.sql.SQLException;
import java.time.OffsetDateTime;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;
import org.hibernate.exception.ConstraintViolationException;
import org.mockito.ArgumentCaptor;
import org.mockito.ArgumentMatchers;
import org.mockito.InOrder;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.Spy;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageImpl;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.domain.Specification;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionDefinition;

import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertDoesNotThrow;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertSame;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.inOrder;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
@DisplayName("Test class: OrganizationalUnitServiceImpl")
class OrganizationalUnitServiceImplTest {
    @Mock
    private OrganizationalUnitRepository organizationalUnitRepository;

    @Mock
    private OrganizationalUnitDistinctViewRepository organizationalUnitDistinctViewRepository;

    @Mock
    private OrganizationalUnitAccountViewRepository organizationalUnitAccountViewRepository;

    @Mock
    private OrganizationalUnitAccountRepository organizationalUnitAccountRepository;

    @Mock
    private OrganizationalUnitManagerRepository organizationalUnitManagerRepository;

    @Mock
    private OrganizationalUnitManagerViewRepository organizationalUnitManagerViewRepository;

    @Mock
    private AccountService accountService;

    @Mock
    private RoleRepository roleRepository;

    @Mock
    private OrganizationalUnitRelationRepository organizationalUnitRelationRepository;

    @Mock
    private OrganizationalUnitMapper mapper;

    @Mock
    private OrganizationalUnitRelationMapper relationMapper;

    @Mock
    private OrganizationalUnitStatusRepository organizationalUnitStatusRepository;

    @Spy
    private CommonMapper commonMapper = new CommonMapper();

    @Mock
    private OrganizationalUnitSuspensionValidator organizationalUnitSuspensionValidator;

    @Mock
    private OrganizationalUnitReactivationValidator organizationalUnitReactivationValidator;

    @Mock
    private SpringQueryExecutor executor;

    @Spy
    private OrganizationalUnitStatusMapperImpl organizationalUnitStatusMapper = new OrganizationalUnitStatusMapperImpl();


    @Mock
    private RlsInterceptor rlsInterceptor;

    @Mock
    private PlatformTransactionManager transactionManager;

    @InjectMocks
    private OrganizationalUnitServiceImpl service;

    private UserPrincipal userPrincipal;

    @BeforeEach
    void setUp() throws NoSuchFieldException, IllegalAccessException {
        Field generatedCommonMapper =
            OrganizationalUnitStatusMapperImpl.class.getDeclaredField("commonMapper");
        generatedCommonMapper.setAccessible(true);
        generatedCommonMapper.set(organizationalUnitStatusMapper, commonMapper);
        userPrincipal = new UserPrincipal();
        userPrincipal.setId(UUID.randomUUID());
        userPrincipal.setEmail("admin@example.com");
    }

    @Test
    @DisplayName("should return the root organizational unit loaded at startup without reading it again")
    void testGetRoot_shouldReturnLoadedRoot() {
        var root = OrganizationalUnit.builder()
            .id(UUID.randomUUID())
            .name("root")
            .type("root")
            .build();
        loadRoot(root);

        assertEquals(root, service.getRoot());
        assertEquals(root, service.getRoot());
        verify(organizationalUnitRepository, times(1)).findByNameAndType("root", "root");
    }

    @Test
    @DisplayName("should load the root organizational unit in a read-only transaction with a system RLS context")
    void testLoadRoot_shouldReadInSystemTransaction() {
        var root = OrganizationalUnit.builder()
            .id(UUID.randomUUID())
            .name("root")
            .type("root")
            .build();
        when(organizationalUnitRepository.findByNameAndType("root", "root")).thenReturn(Optional.of(root));

        service.loadRoot();

        var definition = ArgumentCaptor.forClass(TransactionDefinition.class);
        var inOrder = inOrder(transactionManager, rlsInterceptor, organizationalUnitRepository);
        inOrder.verify(transactionManager).getTransaction(definition.capture());
        inOrder.verify(rlsInterceptor).securizeAsSystem();
        inOrder.verify(organizationalUnitRepository).findByNameAndType("root", "root");
        inOrder.verify(transactionManager).commit(any());
        assertTrue(definition.getValue().isReadOnly());
    }

    @Test
    @DisplayName("should throw exception without root organizational unit")
    void testLoadRoot_shouldThrowException() {
        when(organizationalUnitRepository.findByNameAndType(any(), any())).thenReturn(Optional.empty());

        var exception = assertThrows(ApiException.class,
            () -> service.loadRoot());
        assertEquals(500, exception.getStatusCode());
        assertEquals("error.organizational.unit.root.not_found", exception.getError().key());
    }

    @Test
    @DisplayName("should throw exception with root name")
    void testCreate_shouldThrowExceptionOnRootName() {
        var entity = new OrganizationalUnitRecord(UUID.randomUUID(), "root", "test", Map.of());

        var exception = assertThrows(ApiException.class,
            () -> service.create(userPrincipal, entity));
        assertEquals(400, exception.getStatusCode());
        assertEquals("error.organizational.unit.root", exception.getError().key());
    }

    @Test
    @DisplayName("should throw exception with root type")
    void testCreate_shouldThrowExceptionOnRootType() {
        var entity = new OrganizationalUnitRecord(UUID.randomUUID(), "test", "root", Map.of());

        var exception = assertThrows(ApiException.class,
            () -> service.create(userPrincipal, entity));
        assertEquals(400, exception.getStatusCode());
        assertEquals("error.organizational.unit.root", exception.getError().key());
    }

    @Test
    @DisplayName("should throw exception with unknown parent")
    void testCreate_shouldThrowExceptionOnUnknownParent() {
        var uuid = UUID.randomUUID();
        var entity = new OrganizationalUnitRecord(uuid, "test", "test", Map.of());
        when(organizationalUnitRepository.findById(uuid)).thenReturn(Optional.empty());

        var exception = assertThrows(ApiException.class,
            () -> service.create(userPrincipal, entity));
        assertEquals(404, exception.getStatusCode());
        assertEquals("error.organizational.unit.not_found", exception.getError().key());
        assertEquals(uuid.toString(), exception.getError().context().get("id"));
        verify(organizationalUnitRepository, never()).save(any());
        verify(organizationalUnitRelationRepository, never()).save(any());
    }

    @Test
    @DisplayName("should throw exception with same name and type")
    void testCreate_shouldThrowExceptionOnSameNameAndType() {
        var uuid = UUID.randomUUID();
        var entity = new OrganizationalUnitRecord(uuid, "test", "test", Map.of());
        when(organizationalUnitRepository.findById(uuid)).thenReturn(Optional.of(new OrganizationalUnit()));
        when(organizationalUnitRepository.findByNameAndType("test", "test")).thenReturn(Optional.of(new OrganizationalUnit()));

        var exception = assertThrows(ApiException.class,
            () -> service.create(userPrincipal, entity));
        assertEquals(400, exception.getStatusCode());
        assertEquals("error.organizational.unit.already_exists", exception.getError().key());
        assertEquals("test", exception.getError().context().get("name"));
        assertEquals("test", exception.getError().context().get("type"));
        verify(organizationalUnitRepository, never()).save(any());
        verify(organizationalUnitRelationRepository, never()).save(any());
    }

    @Test
    @DisplayName("should create valid organizational unit")
    void testCreate_shouldCreateValidOrganizationalUnit() {
        var uuid = UUID.randomUUID();
        var root = OrganizationalUnit.builder()
            .id(uuid)
            .name("root")
            .type("root")
            .build();

        var expected = OrganizationalUnit.builder()
            .id(UUID.randomUUID())
            .name("test")
            .type("test")
            .build();
        var entity = new OrganizationalUnitRecord(uuid, "test", "test", Map.of());
        var relation = OrganizationalUnitRelation.builder()
            .id(UUID.randomUUID())
            .parentId(root.getId())
            .childId(expected.getId())
            .build();

        when(organizationalUnitRepository.findById(uuid)).thenReturn(Optional.of(root));
        when(organizationalUnitRepository.findByNameAndType(any(), any())).thenReturn(Optional.empty());
        when(organizationalUnitRepository.save(any())).thenReturn(expected);
        when(relationMapper.toEntity(any(), any(), any())).thenReturn(relation);
        when(organizationalUnitRelationRepository.save(relation)).thenReturn(relation);

        var result = service.create(userPrincipal, entity);
        assertEquals(expected, result);

        var inOrder = inOrder(rlsInterceptor, organizationalUnitRepository);
        inOrder.verify(rlsInterceptor, times(2)).securize(userPrincipal);
        inOrder.verify(organizationalUnitRepository).findById(uuid);
    }

    @Test
    @DisplayName("should throw exception with unknown entity")
    void testFindById_shouldThrowExceptionOnUnknownEntity() {
        var uuid = UUID.randomUUID();
        when(organizationalUnitRepository.findById(uuid)).thenReturn(Optional.empty());

        var exception = assertThrows(ApiException.class,
            () -> service.findById(userPrincipal, uuid));
        assertEquals(404, exception.getStatusCode());
        assertEquals("error.organizational.unit.not_found", exception.getError().key());
        assertEquals(uuid.toString(), exception.getError().context().get("id"));

        var inOrder = inOrder(rlsInterceptor, organizationalUnitRepository);
        inOrder.verify(rlsInterceptor).securize(userPrincipal);
        inOrder.verify(organizationalUnitRepository).findById(uuid);
    }

    @Test
    @DisplayName("findViewById should return the view of the organizational unit")
    void testFindViewById_shouldReturnView() {
        var uuid = UUID.randomUUID();
        var view = new OrganizationalUnitDistinctView();
        when(organizationalUnitDistinctViewRepository.findFirstById(uuid)).thenReturn(Optional.of(view));

        var result = service.findViewById(userPrincipal, uuid);

        assertEquals(view, result);

        var inOrder = inOrder(rlsInterceptor, organizationalUnitDistinctViewRepository);
        inOrder.verify(rlsInterceptor).securize(userPrincipal);
        inOrder.verify(organizationalUnitDistinctViewRepository).findFirstById(uuid);
    }

    @Test
    @DisplayName("should delete an existing organizational unit and its avatar")
    void testDeleteById_shouldDeleteWhenFound() {
        var rootUuid = UUID.randomUUID();
        var uuid = UUID.randomUUID();
        var root = OrganizationalUnit.builder()
            .id(rootUuid)
            .name("root")
            .type("root")
            .build();

        loadRoot(root);
        when(organizationalUnitRepository.existsById(uuid)).thenReturn(true);

        service.deleteById(userPrincipal, uuid);

        verify(organizationalUnitRepository).deleteById(uuid);

        var inOrder = inOrder(rlsInterceptor, organizationalUnitRepository);
        inOrder.verify(rlsInterceptor, times(2)).securize(userPrincipal);
        inOrder.verify(organizationalUnitRepository).existsById(uuid);
    }

    @Test
    @DisplayName("Should call repository with specification and pageable")
    void testFindAll_shouldDelegateToRepository() {
        var pageable = PageRequest.of(0, 10);
        var entity = new OrganizationalUnitDistinctView();
        var filters = new OrganizationalUnitViewQueryFilterDto();
        when(executor.findDistinctPageEntities(
            ArgumentMatchers.any(),
            ArgumentMatchers.any(),
            ArgumentMatchers.any(),
            ArgumentMatchers.any()))
            .thenReturn(new PageImpl<>(List.of(entity)));

        Page<OrganizationalUnitDistinctView> result = service.findAll(userPrincipal, filters, pageable);

        assertNotNull(result);
        assertEquals(1, result.getTotalElements());
        verify(executor).findDistinctPageEntities(
            ArgumentMatchers.any(),
            ArgumentMatchers.any(),
            ArgumentMatchers.any(),
            ArgumentMatchers.any());

        var inOrder = inOrder(rlsInterceptor, executor);
        inOrder.verify(rlsInterceptor).securize(userPrincipal);
        inOrder.verify(executor).findDistinctPageEntities(
            ArgumentMatchers.any(), ArgumentMatchers.any(), ArgumentMatchers.any(), ArgumentMatchers.any());
    }

    @Test
    @DisplayName("Should call repository with specification and pageable")
    void testFindAllAccounts_shouldDelegateToRepository() {
        var pageable = PageRequest.of(0, 10);
        var entity = new OrganizationalUnitAccountView();
        var filters = new OrganizationalUnitAccountViewQueryFilterDto();
        when(organizationalUnitAccountViewRepository.findAll(
            ArgumentMatchers.<Specification<OrganizationalUnitAccountView>>any(),
            any(Pageable.class)))
            .thenReturn(new PageImpl<>(List.of(entity)));

        Page<OrganizationalUnitAccountView> result = service.findAllAccounts(userPrincipal, filters, pageable);

        assertNotNull(result);
        assertEquals(1, result.getTotalElements());
        verify(organizationalUnitAccountViewRepository).findAll(
            ArgumentMatchers.any(),
            any(Pageable.class));

        var inOrder = inOrder(rlsInterceptor, organizationalUnitAccountViewRepository);
        inOrder.verify(rlsInterceptor).securize(userPrincipal);
        inOrder.verify(organizationalUnitAccountViewRepository).findAll(
            ArgumentMatchers.<Specification<OrganizationalUnitAccountView>>any(), any(Pageable.class));
    }

    @Test
    @DisplayName("should attach an account to an organizational unit")
    void testAttachAccount_shouldSaveRelation() {
        var organizationalUnitId = UUID.randomUUID();
        var accountId = UUID.randomUUID();
        var roleId = UUID.randomUUID();
        var record = new OrganizationalUnitAccountRecord(accountId, roleId, Map.of("key", "value"));

        when(organizationalUnitRepository.existsById(organizationalUnitId)).thenReturn(true);
        when(roleRepository.existsById(roleId)).thenReturn(true);
        when(organizationalUnitAccountRepository.existsByOrganizationalUnitIdAndAccountId(organizationalUnitId,
            accountId)).thenReturn(false);
        when(organizationalUnitAccountRepository.save(any(OrganizationalUnitAccount.class)))
            .thenAnswer(invocation -> invocation.getArgument(0));

        var result = service.attachAccount(userPrincipal, organizationalUnitId, record);

        assertEquals(organizationalUnitId, result.getOrganizationalUnitId());
        assertEquals(accountId, result.getAccountId());
        assertEquals(roleId, result.getRoleId());
        assertEquals(Map.of("key", "value"), result.getExtraParameters());
        assertEquals(userPrincipal.getId(), result.getCreatedBy());
        assertEquals(userPrincipal.getId(), result.getUpdatedBy());
        verify(accountService).existsById(userPrincipal, accountId);

        var inOrder = inOrder(rlsInterceptor, organizationalUnitRepository);
        inOrder.verify(rlsInterceptor, times(2)).securize(userPrincipal);
        inOrder.verify(organizationalUnitRepository).existsById(organizationalUnitId);
    }

    @Test
    @DisplayName("should throw exception on attach with unknown organizational unit")
    void testAttachAccount_shouldThrowExceptionOnUnknownOrganizationalUnit() {
        var organizationalUnitId = UUID.randomUUID();
        var record = new OrganizationalUnitAccountRecord(UUID.randomUUID(), UUID.randomUUID(), Map.of());

        when(organizationalUnitRepository.existsById(organizationalUnitId)).thenReturn(false);

        var exception = assertThrows(ApiException.class,
            () -> service.attachAccount(userPrincipal, organizationalUnitId, record));
        assertEquals(404, exception.getStatusCode());
        assertEquals("error.organizational.unit.not_found", exception.getError().key());
    }

    @Test
    @DisplayName("should throw exception on attach with unknown account")
    void testAttachAccount_shouldThrowExceptionOnUnknownAccount() {
        var organizationalUnitId = UUID.randomUUID();
        var accountId = UUID.randomUUID();
        var roleId = UUID.randomUUID();
        var record = new OrganizationalUnitAccountRecord(accountId, roleId, Map.of());

        when(organizationalUnitRepository.existsById(organizationalUnitId)).thenReturn(true);
        doThrow(new ApiException(404, I18nMessage.of("error.account.not_found")))
            .when(accountService).existsById(userPrincipal, accountId);

        var exception = assertThrows(ApiException.class,
            () -> service.attachAccount(userPrincipal, organizationalUnitId, record));
        assertEquals(404, exception.getStatusCode());
        assertEquals("error.account.not_found", exception.getError().key());
    }

    @Test
    @DisplayName("should throw exception on attach with unknown role")
    void testAttachAccount_shouldThrowExceptionOnUnknownRole() {
        var organizationalUnitId = UUID.randomUUID();
        var accountId = UUID.randomUUID();
        var roleId = UUID.randomUUID();
        var record = new OrganizationalUnitAccountRecord(accountId, roleId, Map.of());

        when(organizationalUnitRepository.existsById(organizationalUnitId)).thenReturn(true);
        when(roleRepository.existsById(roleId)).thenReturn(false);

        var exception = assertThrows(ApiException.class,
            () -> service.attachAccount(userPrincipal, organizationalUnitId, record));
        assertEquals(404, exception.getStatusCode());
        assertEquals("error.role.not_found", exception.getError().key());
        verify(organizationalUnitAccountRepository, never()).save(any());
    }

    @Test
    @DisplayName("should throw exception on attach with already attached account")
    void testAttachAccount_shouldThrowExceptionOnAlreadyAttachedAccount() {
        var organizationalUnitId = UUID.randomUUID();
        var accountId = UUID.randomUUID();
        var roleId = UUID.randomUUID();
        var record = new OrganizationalUnitAccountRecord(accountId, roleId, Map.of());

        when(organizationalUnitRepository.existsById(organizationalUnitId)).thenReturn(true);
        when(roleRepository.existsById(roleId)).thenReturn(true);
        when(organizationalUnitAccountRepository.existsByOrganizationalUnitIdAndAccountId(organizationalUnitId,
            accountId)).thenReturn(true);

        var exception = assertThrows(ApiException.class,
            () -> service.attachAccount(userPrincipal, organizationalUnitId, record));
        assertEquals(400, exception.getStatusCode());
        assertEquals("error.organizational.unit.account.already_attached", exception.getError().key());
        verify(organizationalUnitAccountRepository, never()).save(any());
    }

    @Test
    @DisplayName("should update the relationship extra parameters")
    void testUpdateAccountRelation_shouldUpdateExtraParameters() {
        var organizationalUnitId = UUID.randomUUID();
        var accountId = UUID.randomUUID();
        var record = new OrganizationalUnitAccountUpdateRecord(null, Map.of("key", "updated"));
        var entity = OrganizationalUnitAccount.builder()
            .id(UUID.randomUUID())
            .organizationalUnitId(organizationalUnitId)
            .accountId(accountId)
            .extraParameters(Map.of("key", "value"))
            .build();

        when(organizationalUnitRepository.existsById(organizationalUnitId)).thenReturn(true);
        when(organizationalUnitAccountRepository.findByOrganizationalUnitIdAndAccountId(organizationalUnitId,
            accountId)).thenReturn(Optional.of(entity));
        when(organizationalUnitAccountRepository.save(any(OrganizationalUnitAccount.class)))
            .thenAnswer(invocation -> invocation.getArgument(0));

        var result = service.updateAccountRelation(userPrincipal, organizationalUnitId, accountId, record);

        assertEquals(Map.of("key", "updated"), result.getExtraParameters());
        assertEquals(userPrincipal.getId(), result.getUpdatedBy());

        var inOrder = inOrder(rlsInterceptor, organizationalUnitRepository);
        inOrder.verify(rlsInterceptor, times(2)).securize(userPrincipal);
        inOrder.verify(organizationalUnitRepository).existsById(organizationalUnitId);
    }

    @Test
    @DisplayName("should update the functional role of the relationship")
    void testUpdateAccountRelation_shouldUpdateRole() {
        var organizationalUnitId = UUID.randomUUID();
        var accountId = UUID.randomUUID();
        var roleId = UUID.randomUUID();
        var record = new OrganizationalUnitAccountUpdateRecord(roleId, null);
        var entity = OrganizationalUnitAccount.builder()
            .id(UUID.randomUUID())
            .organizationalUnitId(organizationalUnitId)
            .accountId(accountId)
            .roleId(UUID.randomUUID())
            .extraParameters(Map.of("key", "value"))
            .build();

        when(organizationalUnitRepository.existsById(organizationalUnitId)).thenReturn(true);
        when(organizationalUnitAccountRepository.findByOrganizationalUnitIdAndAccountId(organizationalUnitId,
            accountId)).thenReturn(Optional.of(entity));
        when(roleRepository.existsById(roleId)).thenReturn(true);
        when(organizationalUnitAccountRepository.save(any(OrganizationalUnitAccount.class)))
            .thenAnswer(invocation -> invocation.getArgument(0));

        var result = service.updateAccountRelation(userPrincipal, organizationalUnitId, accountId, record);

        assertEquals(roleId, result.getRoleId());
        assertEquals(Map.of("key", "value"), result.getExtraParameters());
        assertEquals(userPrincipal.getId(), result.getUpdatedBy());
    }

    @Test
    @DisplayName("should throw exception on update with unknown role")
    void testUpdateAccountRelation_shouldThrowExceptionOnUnknownRole() {
        var organizationalUnitId = UUID.randomUUID();
        var accountId = UUID.randomUUID();
        var roleId = UUID.randomUUID();
        var record = new OrganizationalUnitAccountUpdateRecord(roleId, null);
        var entity = OrganizationalUnitAccount.builder()
            .id(UUID.randomUUID())
            .organizationalUnitId(organizationalUnitId)
            .accountId(accountId)
            .build();

        when(organizationalUnitRepository.existsById(organizationalUnitId)).thenReturn(true);
        when(organizationalUnitAccountRepository.findByOrganizationalUnitIdAndAccountId(organizationalUnitId,
            accountId)).thenReturn(Optional.of(entity));
        when(roleRepository.existsById(roleId)).thenReturn(false);

        var exception = assertThrows(ApiException.class,
            () -> service.updateAccountRelation(userPrincipal, organizationalUnitId, accountId, record));
        assertEquals(404, exception.getStatusCode());
        assertEquals("error.role.not_found", exception.getError().key());
        verify(organizationalUnitAccountRepository, never()).save(any(OrganizationalUnitAccount.class));
    }

    @Test
    @DisplayName("should throw exception on update with unknown organizational unit")
    void testUpdateAccountRelation_shouldThrowExceptionOnUnknownOrganizationalUnit() {
        var organizationalUnitId = UUID.randomUUID();
        var accountId = UUID.randomUUID();
        var record = new OrganizationalUnitAccountUpdateRecord(null, Map.of());

        when(organizationalUnitRepository.existsById(organizationalUnitId)).thenReturn(false);

        var exception = assertThrows(ApiException.class,
            () -> service.updateAccountRelation(userPrincipal, organizationalUnitId, accountId, record));
        assertEquals(404, exception.getStatusCode());
        assertEquals("error.organizational.unit.not_found", exception.getError().key());
    }

    @Test
    @DisplayName("should throw exception on update with not attached account")
    void testUpdateAccountRelation_shouldThrowExceptionOnNotAttachedAccount() {
        var organizationalUnitId = UUID.randomUUID();
        var accountId = UUID.randomUUID();
        var record = new OrganizationalUnitAccountUpdateRecord(null, Map.of());

        when(organizationalUnitRepository.existsById(organizationalUnitId)).thenReturn(true);
        when(organizationalUnitAccountRepository.findByOrganizationalUnitIdAndAccountId(organizationalUnitId,
            accountId)).thenReturn(Optional.empty());

        var exception = assertThrows(ApiException.class,
            () -> service.updateAccountRelation(userPrincipal, organizationalUnitId, accountId, record));
        assertEquals(404, exception.getStatusCode());
        assertEquals("error.organizational.unit.account.not_attached", exception.getError().key());
    }

    @Test
    @DisplayName("should detach an account from an organizational unit")
    void testDetachAccount_shouldDeleteRelation() {
        var organizationalUnitId = UUID.randomUUID();
        var accountId = UUID.randomUUID();
        var entity = OrganizationalUnitAccount.builder()
            .id(UUID.randomUUID())
            .organizationalUnitId(organizationalUnitId)
            .accountId(accountId)
            .build();

        when(organizationalUnitRepository.existsById(organizationalUnitId)).thenReturn(true);
        when(organizationalUnitAccountRepository.findByOrganizationalUnitIdAndAccountId(organizationalUnitId,
            accountId)).thenReturn(Optional.of(entity));

        assertDoesNotThrow(() -> service.detachAccount(userPrincipal, organizationalUnitId, accountId));

        verify(organizationalUnitAccountRepository).delete(entity);

        var inOrder = inOrder(rlsInterceptor, organizationalUnitRepository);
        inOrder.verify(rlsInterceptor, times(2)).securize(userPrincipal);
        inOrder.verify(organizationalUnitRepository).existsById(organizationalUnitId);
    }

    @Test
    @DisplayName("should throw exception on detach with unknown organizational unit")
    void testDetachAccount_shouldThrowExceptionOnUnknownOrganizationalUnit() {
        var organizationalUnitId = UUID.randomUUID();
        var accountId = UUID.randomUUID();

        when(organizationalUnitRepository.existsById(organizationalUnitId)).thenReturn(false);

        var exception = assertThrows(ApiException.class,
            () -> service.detachAccount(userPrincipal, organizationalUnitId, accountId));
        assertEquals(404, exception.getStatusCode());
        assertEquals("error.organizational.unit.not_found", exception.getError().key());
    }

    @Test
    @DisplayName("should throw exception on detach with not attached account")
    void testDetachAccount_shouldThrowExceptionOnNotAttachedAccount() {
        var organizationalUnitId = UUID.randomUUID();
        var accountId = UUID.randomUUID();

        when(organizationalUnitRepository.existsById(organizationalUnitId)).thenReturn(true);
        when(organizationalUnitAccountRepository.findByOrganizationalUnitIdAndAccountId(organizationalUnitId,
            accountId)).thenReturn(Optional.empty());

        var exception = assertThrows(ApiException.class,
            () -> service.detachAccount(userPrincipal, organizationalUnitId, accountId));
        assertEquals(404, exception.getStatusCode());
        assertEquals("error.organizational.unit.account.not_attached", exception.getError().key());
        verify(organizationalUnitAccountRepository, never()).delete(any(OrganizationalUnitAccount.class));
    }

    @Test
    @DisplayName("should find the managers through the view repository")
    void testFindAllManagers_shouldDelegateToRepository() {
        var pageable = PageRequest.of(0, 10);
        var entity = new OrganizationalUnitManagerView();
        var filters = new OrganizationalUnitManagerViewQueryFilterDto();
        when(organizationalUnitManagerViewRepository.findAll(
            ArgumentMatchers.<Specification<OrganizationalUnitManagerView>>any(),
            any(Pageable.class)))
            .thenReturn(new PageImpl<>(List.of(entity)));

        Page<OrganizationalUnitManagerView> result = service.findAllManagers(userPrincipal, filters, pageable);

        assertNotNull(result);
        assertEquals(1, result.getTotalElements());
        verify(organizationalUnitManagerViewRepository).findAll(
            ArgumentMatchers.<Specification<OrganizationalUnitManagerView>>any(),
            any(Pageable.class));

        var inOrder = inOrder(rlsInterceptor, organizationalUnitManagerViewRepository);
        inOrder.verify(rlsInterceptor).securize(userPrincipal);
        inOrder.verify(organizationalUnitManagerViewRepository).findAll(
            ArgumentMatchers.<Specification<OrganizationalUnitManagerView>>any(), any(Pageable.class));
    }

    @Test
    @DisplayName("should add a manager to an organizational unit")
    void testAddManager_shouldSaveManager() {
        var organizationalUnitId = UUID.randomUUID();
        var accountId = UUID.randomUUID();

        when(organizationalUnitRepository.existsById(organizationalUnitId)).thenReturn(true);
        when(organizationalUnitManagerRepository.existsByOrganizationalUnitIdAndAccountId(organizationalUnitId,
            accountId)).thenReturn(false);
        when(organizationalUnitManagerRepository.saveAndFlush(any(OrganizationalUnitManager.class)))
            .thenAnswer(invocation -> invocation.getArgument(0));

        var result = service.addManager(userPrincipal, organizationalUnitId,
            new OrganizationalUnitManagerRecord(accountId));

        assertEquals(organizationalUnitId, result.getOrganizationalUnitId());
        assertEquals(accountId, result.getAccountId());
        assertEquals(userPrincipal.getId(), result.getCreatedBy());
        assertEquals(userPrincipal.getId(), result.getUpdatedBy());
        verify(accountService).existsById(userPrincipal, accountId);

        var inOrder = inOrder(rlsInterceptor, organizationalUnitRepository);
        inOrder.verify(rlsInterceptor, times(2)).securize(userPrincipal);
        inOrder.verify(organizationalUnitRepository).existsById(organizationalUnitId);
    }

    @Test
    @DisplayName("should throw exception on add manager with unknown organizational unit")
    void testAddManager_shouldThrowExceptionOnUnknownOrganizationalUnit() {
        var organizationalUnitId = UUID.randomUUID();
        var record = new OrganizationalUnitManagerRecord(UUID.randomUUID());

        when(organizationalUnitRepository.existsById(organizationalUnitId)).thenReturn(false);

        var exception = assertThrows(ApiException.class,
            () -> service.addManager(userPrincipal, organizationalUnitId, record));
        assertEquals(404, exception.getStatusCode());
        assertEquals("error.organizational.unit.not_found", exception.getError().key());
        verify(organizationalUnitManagerRepository, never()).saveAndFlush(any());
    }

    @Test
    @DisplayName("should throw exception on add manager with unknown account")
    void testAddManager_shouldThrowExceptionOnUnknownAccount() {
        var organizationalUnitId = UUID.randomUUID();
        var accountId = UUID.randomUUID();
        var record = new OrganizationalUnitManagerRecord(accountId);

        when(organizationalUnitRepository.existsById(organizationalUnitId)).thenReturn(true);
        doThrow(new ApiException(404, I18nMessage.of("error.account.not_found")))
            .when(accountService).existsById(userPrincipal, accountId);

        var exception = assertThrows(ApiException.class,
            () -> service.addManager(userPrincipal, organizationalUnitId, record));
        assertEquals(404, exception.getStatusCode());
        assertEquals("error.account.not_found", exception.getError().key());
        verify(organizationalUnitManagerRepository, never()).saveAndFlush(any());
    }

    @Test
    @DisplayName("should throw exception on add manager with an account already manager")
    void testAddManager_shouldThrowExceptionOnAlreadyManager() {
        var organizationalUnitId = UUID.randomUUID();
        var accountId = UUID.randomUUID();
        var record = new OrganizationalUnitManagerRecord(accountId);

        when(organizationalUnitRepository.existsById(organizationalUnitId)).thenReturn(true);
        when(organizationalUnitManagerRepository.existsByOrganizationalUnitIdAndAccountId(organizationalUnitId,
            accountId)).thenReturn(true);

        var exception = assertThrows(ApiException.class,
            () -> service.addManager(userPrincipal, organizationalUnitId, record));
        assertEquals(400, exception.getStatusCode());
        assertEquals("error.organizational.unit.manager.already_exists", exception.getError().key());
        verify(organizationalUnitManagerRepository, never()).saveAndFlush(any());
    }

    @Test
    @DisplayName("should throw a 400 when a concurrent request added the same manager first")
    void testAddManager_shouldThrowExceptionWhenManagerAddedConcurrently() {
        var organizationalUnitId = UUID.randomUUID();
        var accountId = UUID.randomUUID();
        var record = new OrganizationalUnitManagerRecord(accountId);

        when(organizationalUnitRepository.existsById(organizationalUnitId)).thenReturn(true);
        when(organizationalUnitManagerRepository.existsByOrganizationalUnitIdAndAccountId(organizationalUnitId,
            accountId)).thenReturn(false);
        when(organizationalUnitManagerRepository.saveAndFlush(any(OrganizationalUnitManager.class)))
            .thenThrow(new DataIntegrityViolationException("uk_organizational_unit_managers_oun_id_act_id",
                new SQLException("duplicate key value violates unique constraint", "23505")));

        var exception = assertThrows(ApiException.class,
            () -> service.addManager(userPrincipal, organizationalUnitId, record));
        assertEquals(400, exception.getStatusCode());
        assertEquals("error.organizational.unit.manager.already_exists", exception.getError().key());
    }

    @ParameterizedTest
    @CsvSource({
        "organizational_unit_managers_oun_id_fkey, error.organizational.unit.not_found",
        "organizational_unit_managers_act_id_fkey, error.account.not_found"
    })
    @DisplayName("should throw the 404 of the organizational unit or the account deleted by a concurrent request")
    void testAddManager_shouldThrowNotFoundWhenReferenceDeletedConcurrently(final String constraint,
                                                                            final String errorKey) {
        var organizationalUnitId = UUID.randomUUID();
        var accountId = UUID.randomUUID();
        var record = new OrganizationalUnitManagerRecord(accountId);

        when(organizationalUnitRepository.existsById(organizationalUnitId)).thenReturn(true);
        when(organizationalUnitManagerRepository.existsByOrganizationalUnitIdAndAccountId(organizationalUnitId,
            accountId)).thenReturn(false);
        // The checks pass, but a concurrent request deletes the reference before the flush.
        var sqlException = new SQLException("insert or update on table \"organizational_unit_managers\" violates "
            + "foreign key constraint \"" + constraint + "\"", "23503");
        when(organizationalUnitManagerRepository.saveAndFlush(any(OrganizationalUnitManager.class)))
            .thenThrow(new DataIntegrityViolationException("foreign key",
                new ConstraintViolationException("could not execute statement", sqlException, constraint)));

        var exception = assertThrows(ApiException.class,
            () -> service.addManager(userPrincipal, organizationalUnitId, record));
        assertEquals(404, exception.getStatusCode());
        assertEquals(errorKey, exception.getError().key());
    }

    @Test
    @DisplayName("should rethrow a foreign key violation whose constraint is not known")
    void testAddManager_shouldRethrowUnknownForeignKeyViolation() {
        var organizationalUnitId = UUID.randomUUID();
        var accountId = UUID.randomUUID();
        var record = new OrganizationalUnitManagerRecord(accountId);

        when(organizationalUnitRepository.existsById(organizationalUnitId)).thenReturn(true);
        when(organizationalUnitManagerRepository.existsByOrganizationalUnitIdAndAccountId(organizationalUnitId,
            accountId)).thenReturn(false);
        var foreignKeyViolation = new DataIntegrityViolationException("foreign key",
            new SQLException("insert or update violates foreign key constraint", "23503"));
        when(organizationalUnitManagerRepository.saveAndFlush(any(OrganizationalUnitManager.class)))
            .thenThrow(foreignKeyViolation);

        var exception = assertThrows(DataIntegrityViolationException.class,
            () -> service.addManager(userPrincipal, organizationalUnitId, record));
        assertSame(foreignKeyViolation, exception);
    }

    @Test
    @DisplayName("should rethrow the database rejections other than a manager added or a reference deleted")
    void testAddManager_shouldRethrowOtherIntegrityViolations() {
        var organizationalUnitId = UUID.randomUUID();
        var accountId = UUID.randomUUID();
        var record = new OrganizationalUnitManagerRecord(accountId);

        when(organizationalUnitRepository.existsById(organizationalUnitId)).thenReturn(true);
        when(organizationalUnitManagerRepository.existsByOrganizationalUnitIdAndAccountId(organizationalUnitId,
            accountId)).thenReturn(false);
        var notNullViolation = new DataIntegrityViolationException("not null",
            new SQLException("null value in column \"created_by\" violates not-null constraint", "23502"));
        when(organizationalUnitManagerRepository.saveAndFlush(any(OrganizationalUnitManager.class)))
            .thenThrow(notNullViolation);

        var exception = assertThrows(DataIntegrityViolationException.class,
            () -> service.addManager(userPrincipal, organizationalUnitId, record));
        assertSame(notNullViolation, exception);
    }

    @Test
    @DisplayName("should remove a manager from an organizational unit")
    void testRemoveManager_shouldDeleteManager() {
        var organizationalUnitId = UUID.randomUUID();
        var accountId = UUID.randomUUID();
        var entity = OrganizationalUnitManager.builder()
            .id(UUID.randomUUID())
            .organizationalUnitId(organizationalUnitId)
            .accountId(accountId)
            .build();

        when(organizationalUnitRepository.existsById(organizationalUnitId)).thenReturn(true);
        when(organizationalUnitManagerRepository.findByOrganizationalUnitIdAndAccountId(organizationalUnitId,
            accountId)).thenReturn(Optional.of(entity));

        assertDoesNotThrow(() -> service.removeManager(userPrincipal, organizationalUnitId, accountId));

        InOrder order = inOrder(rlsInterceptor, organizationalUnitRepository, organizationalUnitManagerRepository);
        order.verify(rlsInterceptor, times(2)).securize(userPrincipal);
        order.verify(organizationalUnitRepository).existsById(organizationalUnitId);
        order.verify(organizationalUnitManagerRepository).delete(entity);
    }

    @Test
    @DisplayName("should throw exception on remove manager with unknown organizational unit")
    void testRemoveManager_shouldThrowExceptionOnUnknownOrganizationalUnit() {
        var organizationalUnitId = UUID.randomUUID();
        var accountId = UUID.randomUUID();

        when(organizationalUnitRepository.existsById(organizationalUnitId)).thenReturn(false);

        var exception = assertThrows(ApiException.class,
            () -> service.removeManager(userPrincipal, organizationalUnitId, accountId));
        assertEquals(404, exception.getStatusCode());
        assertEquals("error.organizational.unit.not_found", exception.getError().key());
        verify(organizationalUnitManagerRepository, never()).delete(any(OrganizationalUnitManager.class));
    }

    @Test
    @DisplayName("should throw exception on remove manager with an account that is not a manager")
    void testRemoveManager_shouldThrowExceptionOnNotManager() {
        var organizationalUnitId = UUID.randomUUID();
        var accountId = UUID.randomUUID();

        when(organizationalUnitRepository.existsById(organizationalUnitId)).thenReturn(true);
        when(organizationalUnitManagerRepository.findByOrganizationalUnitIdAndAccountId(organizationalUnitId,
            accountId)).thenReturn(Optional.empty());

        var exception = assertThrows(ApiException.class,
            () -> service.removeManager(userPrincipal, organizationalUnitId, accountId));
        assertEquals(404, exception.getStatusCode());
        assertEquals("error.organizational.unit.manager.not_found", exception.getError().key());
        verify(organizationalUnitManagerRepository, never()).delete(any(OrganizationalUnitManager.class));
    }

    @Test
    @DisplayName("should throw exception with trying to delete root")
    void testDeleteById_shouldThrowExceptionOnDeleteRoot() {
        var uuid = UUID.randomUUID();
        var root = OrganizationalUnit.builder()
            .id(uuid)
            .name("root")
            .type("root")
            .build();

        loadRoot(root);

        var exception = assertThrows(ApiException.class,
            () -> service.deleteById(userPrincipal, uuid));
        assertEquals(400, exception.getStatusCode());
        assertEquals("error.organizational.unit.root.delete", exception.getError().key());
    }

    @Test
    @DisplayName("should throw exception on unknown id")
    void testDeleteById_shouldThrowExceptionOnUnknownId() {
        var rootUuid = UUID.randomUUID();
        var uuid = UUID.randomUUID();
        var root = OrganizationalUnit.builder()
            .id(rootUuid)
            .name("root")
            .type("root")
            .build();

        loadRoot(root);

        var exception = assertThrows(ApiException.class,
            () -> service.deleteById(userPrincipal, uuid));
        assertEquals(404, exception.getStatusCode());
        assertEquals("error.organizational.unit.not_found", exception.getError().key());
        assertEquals(uuid.toString(), exception.getError().context().get("id"));
    }

    @Test
    @DisplayName("should throw exception with unknown entity")
    void testExistsById_shouldThrowException() {
        var uuid = UUID.randomUUID();

        when(organizationalUnitRepository.existsById(any())).thenReturn(false);

        var exception = assertThrows(ApiException.class,
            () -> service.existsById(userPrincipal, uuid));
        assertEquals(404, exception.getStatusCode());
        assertEquals("error.organizational.unit.not_found", exception.getError().key());
    }

    @Test
    @DisplayName("should not throw exception on valid id")
    void testDeleteById() {
        var uuid = UUID.randomUUID();

        when(organizationalUnitRepository.existsById(any())).thenReturn(true);

        assertDoesNotThrow(() -> service.existsById(userPrincipal, uuid));

        var inOrder = inOrder(rlsInterceptor, organizationalUnitRepository);
        inOrder.verify(rlsInterceptor).securize(userPrincipal);
        inOrder.verify(organizationalUnitRepository).existsById(uuid);
    }

    @Test
    @DisplayName("should throw exception when updating root organizational unit")
    void testUpdate_shouldThrowExceptionOnRootUpdate() {
        var rootId = UUID.randomUUID();

        var root = OrganizationalUnit.builder()
            .id(rootId)
            .name("root")
            .type("root")
            .build();

        loadRoot(root);

        var record = new OrganizationalUnitRecord(rootId, "test", "test", Map.of());

        var exception = assertThrows(ApiException.class, () -> service.update(userPrincipal, rootId, record));

        assertEquals(400, exception.getStatusCode());
        assertEquals("error.organizational.unit.root.update", exception.getError().key());
    }

    @Test
    @DisplayName("should throw exception when updating with root name")
    void testUpdate_shouldThrowExceptionOnRootName() {
        var rootId = UUID.randomUUID();
        var uuid = UUID.randomUUID();

        var root = OrganizationalUnit.builder()
            .id(rootId)
            .name("root")
            .type("root")
            .build();

        loadRoot(root);

        var record = new OrganizationalUnitRecord(UUID.randomUUID(), "root", "test", Map.of());

        var exception = assertThrows(ApiException.class,
            () -> service.update(userPrincipal, uuid, record));

        assertEquals(400, exception.getStatusCode());
        assertEquals("error.organizational.unit.root", exception.getError().key());
    }

    @Test
    @DisplayName("should throw exception when updating with root type")
    void testUpdate_shouldThrowExceptionOnRootType() {
        var rootId = UUID.randomUUID();
        var uuid = UUID.randomUUID();

        var root = OrganizationalUnit.builder()
            .id(rootId)
            .name("root")
            .type("root")
            .build();

        loadRoot(root);
        var record = new OrganizationalUnitRecord(UUID.randomUUID(), "test", "root", Map.of());

        var exception = assertThrows(ApiException.class,
            () -> service.update(userPrincipal, uuid, record));

        assertEquals(400, exception.getStatusCode());
        assertEquals("error.organizational.unit.root", exception.getError().key());
    }

    @Test
    @DisplayName("should throw exception when updating with already existing name and ou")
    void testUpdate_shouldThrowExceptionOnSameNameAndType() {
        var rootId = UUID.randomUUID();
        var uuid = UUID.randomUUID();

        var root = OrganizationalUnit.builder()
            .id(rootId)
            .name("root")
            .type("root")
            .build();

        loadRoot(root);
        when(organizationalUnitRepository.findAll(any(SpringQueryFilterSpecification.class))).thenReturn(List.of(new OrganizationalUnit()));

        var record = new OrganizationalUnitRecord(UUID.randomUUID(), "test", "test", Map.of());

        var exception = assertThrows(ApiException.class,
            () -> service.update(userPrincipal, uuid, record));

        assertEquals(400, exception.getStatusCode());
        assertEquals("error.organizational.unit.already_exists", exception.getError().key());
        assertEquals("test", exception.getError().context().get("name"));
        assertEquals("test", exception.getError().context().get("type"));
    }

    @Test
    @DisplayName("should throw 400 when the name and type are used by an organizational unit that the caller cannot read")
    void testUpdate_shouldThrow400WhenUniqueConstraintIsViolated() {
        var root = OrganizationalUnit.builder().id(UUID.randomUUID()).name("root").type("root").build();
        var uuid = UUID.randomUUID();
        var entity = OrganizationalUnit.builder().id(uuid).name("old").type("old").build();
        var sqlException = new SQLException(
            "duplicate key value violates unique constraint \"uk_organizational_units_type_name\"", "23505");

        loadRoot(root);
        when(organizationalUnitRepository.findById(uuid)).thenReturn(Optional.of(entity));
        doThrow(new DataIntegrityViolationException("duplicate",
            new ConstraintViolationException("could not execute statement", sqlException,
                "uk_organizational_units_type_name")))
            .when(organizationalUnitRepository).saveAndFlush(entity);

        var record = new OrganizationalUnitRecord(UUID.randomUUID(), "new", "new", Map.of());
        var exception = assertThrows(ApiException.class, () -> service.update(userPrincipal, uuid, record));

        assertEquals(400, exception.getStatusCode());
        assertEquals("error.organizational.unit.already_exists", exception.getError().key());
    }

    @Test
    @DisplayName("should rethrow a data integrity violation that is not a unique violation")
    void testUpdate_shouldRethrowViolationThatIsNotUnique() {
        var root = OrganizationalUnit.builder().id(UUID.randomUUID()).name("root").type("root").build();
        var uuid = UUID.randomUUID();
        var entity = OrganizationalUnit.builder().id(uuid).name("old").type("old").build();
        var violation = new DataIntegrityViolationException("check",
            new SQLException("new row violates check constraint", "23514"));

        loadRoot(root);
        when(organizationalUnitRepository.findById(uuid)).thenReturn(Optional.of(entity));
        doThrow(violation).when(organizationalUnitRepository).saveAndFlush(entity);

        var record = new OrganizationalUnitRecord(UUID.randomUUID(), "new", "new", Map.of());
        var exception = assertThrows(DataIntegrityViolationException.class,
            () -> service.update(userPrincipal, uuid, record));

        assertSame(violation, exception);
    }

    @Test
    @DisplayName("should update and save organizational unit")
    void testUpdate_shouldUpdateAndSaveEntity() {
        var rootId = UUID.randomUUID();
        var uuid = UUID.randomUUID();

        var root = OrganizationalUnit.builder()
            .id(rootId)
            .name("root")
            .type("root")
            .build();
        var entity = OrganizationalUnit.builder()
            .id(uuid)
            .name("old")
            .type("old")
            .build();
        var updated = OrganizationalUnit.builder()
            .id(uuid)
            .name("new")
            .type("new")
            .build();

        when(organizationalUnitRepository.findById(uuid)).thenReturn(Optional.of(entity));
        loadRoot(root);
        when(organizationalUnitRepository.saveAndFlush(any())).thenReturn(updated);

        var record = new OrganizationalUnitRecord(UUID.randomUUID(), "new", "new", Map.of());

        var result = service.update(userPrincipal, uuid, record);

        assertEquals(updated, result);

        verify(organizationalUnitRepository, times(1)).saveAndFlush(entity);

        var inOrder = inOrder(rlsInterceptor, organizationalUnitRepository);
        inOrder.verify(rlsInterceptor).securize(userPrincipal);
        inOrder.verify(organizationalUnitRepository).findAll(any(SpringQueryFilterSpecification.class));
        inOrder.verify(rlsInterceptor).securize(userPrincipal);
        inOrder.verify(organizationalUnitRepository).findById(uuid);
    }

    @Test
    @DisplayName("suspend should throw 404 when the organizational unit is unknown")
    void testSuspend_shouldThrowExceptionOnUnknownOrganizationalUnit() {
        var uuid = UUID.randomUUID();
        var record = new OrganizationalUnitSuspensionRecord(
            new PeriodRecord(OffsetDateTime.now().plusDays(1), OffsetDateTime.now().plusDays(5)),
            "REORGANIZATION", "MERGER", "comment");

        when(organizationalUnitRepository.existsById(uuid)).thenReturn(false);

        var exception = assertThrows(ApiException.class,
            () -> service.suspend(userPrincipal, uuid, record));

        assertEquals(404, exception.getStatusCode());
        assertEquals("error.organizational.unit.not_found", exception.getError().key());
        assertEquals(uuid.toString(), exception.getError().context().get("id"));
        verify(organizationalUnitStatusRepository, never()).saveAndFlush(any());
    }

    @Test
    @DisplayName("suspend should throw 404 when the organizational unit has no status row")
    void testSuspend_shouldThrowExceptionOnMissingStatusRow() {
        var uuid = UUID.randomUUID();
        var record = new OrganizationalUnitSuspensionRecord(
            new PeriodRecord(OffsetDateTime.now().plusDays(1), OffsetDateTime.now().plusDays(5)),
            "REORGANIZATION", "MERGER", "comment");

        when(organizationalUnitRepository.existsById(uuid)).thenReturn(true);
        when(organizationalUnitStatusRepository.findByOrganizationalUnitId(uuid)).thenReturn(Optional.empty());

        var exception = assertThrows(ApiException.class,
            () -> service.suspend(userPrincipal, uuid, record));

        assertEquals(404, exception.getStatusCode());
        assertEquals("error.organizational.unit.status.not_found", exception.getError().key());
        assertEquals(uuid.toString(), exception.getError().context().get("id"));
        verify(organizationalUnitStatusRepository, never()).saveAndFlush(any());
    }

    @Test
    @DisplayName("suspend should apply suspension fields, save and return the refreshed view")
    void testSuspend_shouldApplyFieldsSaveAndReturnView() {
        var suspensionStart = OffsetDateTime.now().plusDays(1);
        var suspensionEnd = OffsetDateTime.now().plusDays(5);
        var uuid = UUID.randomUUID();
        var record = new OrganizationalUnitSuspensionRecord(
            new PeriodRecord(suspensionStart, suspensionEnd),
            "REORGANIZATION", "MERGER", "comment");
        var status = OrganizationalUnitStatus.builder()
            .id(UUID.randomUUID())
            .organizationalUnitId(uuid)
            .build();
        var view = new OrganizationalUnitDistinctView();

        when(organizationalUnitRepository.existsById(uuid)).thenReturn(true);
        when(organizationalUnitStatusRepository.findByOrganizationalUnitId(uuid)).thenReturn(Optional.of(status));
        when(organizationalUnitStatusRepository.saveAndFlush(status)).thenReturn(status);
        when(organizationalUnitDistinctViewRepository.findFirstById(uuid)).thenReturn(Optional.of(view));

        var result = service.suspend(userPrincipal, uuid, record);

        assertEquals(view, result);
        assertEquals("REORGANIZATION", status.getSuspensionReason());
        assertEquals("MERGER", status.getSuspensionSubreason());
        assertEquals("comment", status.getSuspensionComment());
        assertEquals(userPrincipal.getId(), status.getUpdatedBy());
        assertEquals(suspensionStart.toInstant(),
            commonMapper.startOf(status.getSuspensionPeriod()).toInstant());
        assertEquals(suspensionEnd.toInstant(),
            commonMapper.endOf(status.getSuspensionPeriod()).toInstant());
        verify(organizationalUnitSuspensionValidator).validate(status, record, uuid);
        verify(organizationalUnitStatusRepository).saveAndFlush(status);

        var inOrder = inOrder(rlsInterceptor, organizationalUnitRepository, organizationalUnitDistinctViewRepository);
        inOrder.verify(rlsInterceptor).securize(userPrincipal);
        inOrder.verify(organizationalUnitRepository).existsById(uuid);
        inOrder.verify(rlsInterceptor).securize(userPrincipal);
        inOrder.verify(organizationalUnitDistinctViewRepository).findFirstById(uuid);
    }

    @Test
    @DisplayName("reactivate should throw 404 when the organizational unit is unknown")
    void testReactivate_shouldThrowExceptionOnUnknownOrganizationalUnit() {
        var uuid = UUID.randomUUID();
        var record = new OrganizationalUnitReactivationRecord("reactivation comment");

        when(organizationalUnitRepository.existsById(uuid)).thenReturn(false);

        var exception = assertThrows(ApiException.class,
            () -> service.reactivate(userPrincipal, uuid, record));

        assertEquals(404, exception.getStatusCode());
        assertEquals("error.organizational.unit.not_found", exception.getError().key());
        assertEquals(uuid.toString(), exception.getError().context().get("id"));
        verify(organizationalUnitStatusRepository, never()).saveAndFlush(any());
    }

    @Test
    @DisplayName("reactivate should throw 404 when the organizational unit has no status row")
    void testReactivate_shouldThrowExceptionOnMissingStatusRow() {
        var uuid = UUID.randomUUID();
        var record = new OrganizationalUnitReactivationRecord("reactivation comment");

        when(organizationalUnitRepository.existsById(uuid)).thenReturn(true);
        when(organizationalUnitStatusRepository.findByOrganizationalUnitId(uuid)).thenReturn(Optional.empty());

        var exception = assertThrows(ApiException.class,
            () -> service.reactivate(userPrincipal, uuid, record));

        assertEquals(404, exception.getStatusCode());
        assertEquals("error.organizational.unit.status.not_found", exception.getError().key());
        assertEquals(uuid.toString(), exception.getError().context().get("id"));
        verify(organizationalUnitStatusRepository, never()).saveAndFlush(any());
    }

    @Test
    @DisplayName("reactivate should lift the suspension, set the comment and return the refreshed view")
    void testReactivate_shouldApplyFieldsSaveAndReturnView() {
        var uuid = UUID.randomUUID();
        var record = new OrganizationalUnitReactivationRecord("reactivation comment");
        var status = OrganizationalUnitStatus.builder()
            .id(UUID.randomUUID())
            .organizationalUnitId(uuid)
            .suspensionPeriod(Range.closedInfinite(OffsetDateTime.now().minusDays(5).toZonedDateTime()))
            .build();
        var view = new OrganizationalUnitDistinctView();

        when(organizationalUnitRepository.existsById(uuid)).thenReturn(true);
        when(organizationalUnitStatusRepository.findByOrganizationalUnitId(uuid)).thenReturn(Optional.of(status));
        when(organizationalUnitStatusRepository.saveAndFlush(status)).thenReturn(status);
        when(organizationalUnitDistinctViewRepository.findFirstById(uuid)).thenReturn(Optional.of(view));

        var result = service.reactivate(userPrincipal, uuid, record);

        assertEquals(view, result);
        assertEquals("reactivation comment", status.getReactivationComment());
        assertEquals(userPrincipal.getId(), status.getUpdatedBy());
        verify(organizationalUnitReactivationValidator).validate(status, record, uuid);
        verify(organizationalUnitStatusRepository).saveAndFlush(status);

        var inOrder = inOrder(rlsInterceptor, organizationalUnitRepository, organizationalUnitDistinctViewRepository);
        inOrder.verify(rlsInterceptor).securize(userPrincipal);
        inOrder.verify(organizationalUnitRepository).existsById(uuid);
        inOrder.verify(rlsInterceptor).securize(userPrincipal);
        inOrder.verify(organizationalUnitDistinctViewRepository).findFirstById(uuid);
    }

    @Test
    @DisplayName("should keep the stored extra parameters when the update record omits them")
    void testUpdate_shouldKeepExtraParametersWhenOmitted() {
        var uuid = UUID.randomUUID();
        var root = OrganizationalUnit.builder().id(UUID.randomUUID()).name("root").type("root").build();
        var entity = OrganizationalUnit.builder()
            .id(uuid)
            .name("old")
            .type("old")
            .extraParameters(Map.of("team", "core"))
            .build();
        when(organizationalUnitRepository.findById(uuid)).thenReturn(Optional.of(entity));
        loadRoot(root);
        when(organizationalUnitRepository.saveAndFlush(any())).thenAnswer(invocation -> invocation.getArgument(0));

        var record = new OrganizationalUnitRecord(UUID.randomUUID(), "new", "new", null);

        var result = service.update(userPrincipal, uuid, record);

        assertEquals(Map.of("team", "core"), result.getExtraParameters());
    }

    @Test
    @DisplayName("should keep the relationship extra parameters when the update record omits them")
    void testUpdateAccountRelation_shouldKeepExtraParametersWhenOmitted() {
        var organizationalUnitId = UUID.randomUUID();
        var accountId = UUID.randomUUID();
        var entity = OrganizationalUnitAccount.builder()
            .id(UUID.randomUUID())
            .organizationalUnitId(organizationalUnitId)
            .accountId(accountId)
            .extraParameters(Map.of("key", "value"))
            .build();
        when(organizationalUnitRepository.existsById(organizationalUnitId)).thenReturn(true);
        when(organizationalUnitAccountRepository.findByOrganizationalUnitIdAndAccountId(organizationalUnitId,
            accountId)).thenReturn(Optional.of(entity));
        when(organizationalUnitAccountRepository.save(any(OrganizationalUnitAccount.class)))
            .thenAnswer(invocation -> invocation.getArgument(0));

        var record = new OrganizationalUnitAccountUpdateRecord(null, null);

        var result = service.updateAccountRelation(userPrincipal, organizationalUnitId, accountId, record);

        assertEquals(Map.of("key", "value"), result.getExtraParameters());
    }

    @Test
    @DisplayName("should attach an account with empty extra parameters when the record omits them")
    void testAttachAccount_shouldDefaultExtraParametersWhenOmitted() {
        var organizationalUnitId = UUID.randomUUID();
        var accountId = UUID.randomUUID();
        var roleId = UUID.randomUUID();
        var record = new OrganizationalUnitAccountRecord(accountId, roleId, null);

        when(organizationalUnitRepository.existsById(organizationalUnitId)).thenReturn(true);
        when(roleRepository.existsById(roleId)).thenReturn(true);
        when(organizationalUnitAccountRepository.existsByOrganizationalUnitIdAndAccountId(organizationalUnitId,
            accountId)).thenReturn(false);
        when(organizationalUnitAccountRepository.save(any(OrganizationalUnitAccount.class)))
            .thenAnswer(invocation -> invocation.getArgument(0));

        var result = service.attachAccount(userPrincipal, organizationalUnitId, record);

        assertEquals(Map.of(), result.getExtraParameters());
    }

    @Test
    @DisplayName("should replace the stored extra parameters when the update record provides them")
    void testUpdate_shouldOverrideExtraParametersWhenProvided() {
        var uuid = UUID.randomUUID();
        var root = OrganizationalUnit.builder().id(UUID.randomUUID()).name("root").type("root").build();
        var entity = OrganizationalUnit.builder()
            .id(uuid)
            .name("old")
            .type("old")
            .extraParameters(Map.of("team", "core"))
            .build();
        when(organizationalUnitRepository.findById(uuid)).thenReturn(Optional.of(entity));
        loadRoot(root);
        when(organizationalUnitRepository.saveAndFlush(any())).thenAnswer(invocation -> invocation.getArgument(0));

        var record = new OrganizationalUnitRecord(UUID.randomUUID(), "new", "new", Map.of("team", "platform"));

        var result = service.update(userPrincipal, uuid, record);

        assertEquals(Map.of("team", "platform"), result.getExtraParameters());
    }

    @Test
    @DisplayName("isManagedBy should be true when the account manages an ancestor of the organizational unit")
    void testIsManagedBy_shouldBeTrueThroughAncestor() {
        var organizationalUnitId = UUID.randomUUID();
        var accountId = UUID.randomUUID();
        when(organizationalUnitManagerRepository.isManagerOfOrganizationalUnitOrAncestor(
            accountId, organizationalUnitId)).thenReturn(true);

        assertTrue(service.isManagedBy(userPrincipal, organizationalUnitId, accountId));

        var inOrder = inOrder(rlsInterceptor, organizationalUnitManagerRepository);
        inOrder.verify(rlsInterceptor).securize(userPrincipal);
        inOrder.verify(organizationalUnitManagerRepository).isManagerOfOrganizationalUnitOrAncestor(
            accountId, organizationalUnitId);
    }

    @Test
    @DisplayName("isManagedBy should be false when the account manages neither the unit nor its ancestors")
    void testIsManagedBy_shouldBeFalseWhenNotManager() {
        var organizationalUnitId = UUID.randomUUID();
        var accountId = UUID.randomUUID();
        when(organizationalUnitManagerRepository.isManagerOfOrganizationalUnitOrAncestor(
            accountId, organizationalUnitId)).thenReturn(false);

        assertFalse(service.isManagedBy(userPrincipal, organizationalUnitId, accountId));
    }

    /**
     * Loads the given root organizational unit into the service, as done at startup.
     */
    private void loadRoot(final OrganizationalUnit root) {
        when(organizationalUnitRepository.findByNameAndType("root", "root")).thenReturn(Optional.of(root));
        service.loadRoot();
    }
}
