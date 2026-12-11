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

import io.github.linagora.linid.im.api.model.account.AccountActivationRecord;
import io.github.linagora.linid.im.api.model.account.AccountDeactivationRecord;
import io.github.linagora.linid.im.api.model.account.AccountMapper;
import io.github.linagora.linid.im.api.model.account.AccountReactivationRecord;
import io.github.linagora.linid.im.api.model.account.AccountRecord;
import io.github.linagora.linid.im.api.model.account.AccountStatusMapperImpl;
import io.github.linagora.linid.im.api.model.account.AccountSuspensionRecord;
import io.github.linagora.linid.im.api.model.account.AccountUpdateRecord;
import io.github.linagora.linid.im.api.model.account.AccountValidityRecord;
import io.github.linagora.linid.im.api.model.common.CommonMapper;
import io.github.linagora.linid.im.api.model.common.PeriodRecord;
import io.github.linagora.linid.im.api.model.user.UserPermissionsDTO;
import io.github.linagora.linid.im.api.model.user.UserPrincipal;
import io.github.linagora.linid.im.api.persistence.interceptor.RlsInterceptor;
import io.github.linagora.linid.im.api.persistence.model.Account;
import io.github.linagora.linid.im.api.persistence.model.AccountDistinctView;
import io.github.linagora.linid.im.api.persistence.model.AccountGroupView;
import io.github.linagora.linid.im.api.persistence.model.AccountGroupViewQueryFilterDto;
import io.github.linagora.linid.im.api.persistence.model.AccountOrganizationalUnitView;
import io.github.linagora.linid.im.api.persistence.model.AccountOrganizationalUnitViewQueryFilterDto;
import io.github.linagora.linid.im.api.persistence.model.AccountSearchResultProjection;
import io.github.linagora.linid.im.api.persistence.model.AccountStatus;
import io.github.linagora.linid.im.api.persistence.model.AccountViewQueryFilterDto;
import io.github.linagora.linid.im.api.persistence.model.OrganizationalUnitAccount;
import io.github.linagora.linid.im.api.persistence.repository.AccountDistinctViewRepository;
import io.github.linagora.linid.im.api.persistence.repository.AccountGroupViewRepository;
import io.github.linagora.linid.im.api.persistence.repository.AccountOrganizationalUnitViewRepository;
import io.github.linagora.linid.im.api.persistence.repository.AccountRepository;
import io.github.linagora.linid.im.api.persistence.repository.AccountStatusRepository;
import io.github.linagora.linid.im.api.persistence.repository.OrganizationalUnitAccountRepository;
import io.github.linagora.linid.im.api.persistence.repository.OrganizationalUnitRepository;
import io.github.linagora.linid.im.api.persistence.repository.RoleRepository;
import io.github.linagora.linid.im.api.service.validation.AccountActivationValidator;
import io.github.linagora.linid.im.api.service.validation.AccountCreationValidator;
import io.github.linagora.linid.im.api.service.validation.AccountDeactivationValidator;
import io.github.linagora.linid.im.api.service.validation.AccountReactivationValidator;
import io.github.linagora.linid.im.api.service.validation.AccountSuspensionValidator;
import io.github.linagora.linid.im.api.service.validation.AccountValidityValidator;
import io.github.linagora.linid.im.corelib.exception.ApiException;
import io.github.linagora.linid.im.corelib.i18n.I18nMessage;
import io.github.zorin95670.executor.SpringQueryExecutor;
import org.springframework.http.HttpStatus;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.MethodSource;
import org.junit.jupiter.params.provider.NullSource;
import org.junit.jupiter.params.provider.ValueSource;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.Spy;
import org.mockito.junit.jupiter.MockitoExtension;
import org.mockito.ArgumentMatchers;
import org.hibernate.exception.ConstraintViolationException;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageImpl;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.data.jpa.domain.Specification;
import org.springframework.transaction.TransactionDefinition;
import org.springframework.transaction.annotation.AnnotationTransactionAttributeSource;

import java.lang.reflect.Field;
import java.sql.SQLException;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.stream.Stream;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
@DisplayName("Test class: AccountServiceImpl")
class AccountServiceImplTest {

    private static final UUID ADMIN_ID = UUID.fromString("00000000-0000-0000-0000-000000000001");
    private static final OffsetDateTime START = OffsetDateTime.parse("2100-01-01T00:00:00Z");
    private static final UUID ROLE_ID = UUID.fromString("00000000-0000-0000-0000-00000000000f");

    @Mock
    private AccountRepository accountRepository;
    @Mock
    private AccountDistinctViewRepository accountDistinctViewRepository;
    @Mock
    private AccountStatusRepository accountStatusRepository;
    @Mock
    private OrganizationalUnitAccountRepository organizationalUnitAccountRepository;
    @Mock
    private AccountOrganizationalUnitViewRepository accountOrganizationalUnitViewRepository;
    @Mock
    private AccountGroupViewRepository accountGroupViewRepository;
    @Mock
    private OrganizationalUnitRepository organizationalUnitRepository;

    @Mock
    private RoleRepository roleRepository;
    @Mock
    private AccountMapper accountMapper;
    @Spy
    private AccountStatusMapperImpl accountStatusMapper = new AccountStatusMapperImpl();
    @Spy
    private CommonMapper commonMapper = new CommonMapper();
    @Mock
    private AccountActivationValidator accountActivationValidator;
    @Mock
    private AccountSuspensionValidator accountSuspensionValidator;
    @Mock
    private AccountDeactivationValidator accountDeactivationValidator;
    @Mock
    private AccountReactivationValidator accountReactivationValidator;
    @Mock
    private AccountValidityValidator accountValidityValidator;
    @Mock
    private AccountCreationValidator accountCreationValidator;
    @Mock
    private SpringQueryExecutor executor;

    @Mock
    private RlsInterceptor rlsInterceptor;
    @Mock
    private UserPermissionService userPermissionService;

    @InjectMocks
    private AccountServiceImpl accountService;
    private UserPrincipal userPrincipal;

    @BeforeEach
    void setUp() throws NoSuchFieldException, IllegalAccessException {
        Field generatedCommonMapper = AccountStatusMapperImpl.class.getDeclaredField("commonMapper");
        generatedCommonMapper.setAccessible(true);
        generatedCommonMapper.set(accountStatusMapper, commonMapper);
        userPrincipal = new UserPrincipal();
        userPrincipal.setId(ADMIN_ID);
        userPrincipal.setEmail("admin@example.com");
    }

    @Test
    @DisplayName("Should create account with correct fields")
    void testCreate_shouldSetAllFields() {
        UUID ouId = UUID.randomUUID();
        var request = new AccountRecord("ext-001", "Doe", "John", "john@example.com",
            new PeriodRecord(START, null), ouId, ROLE_ID, Map.of());
        when(roleRepository.existsById(ROLE_ID)).thenReturn(true);
        Account mappedAccount = new Account();
        mappedAccount.setExternalId("ext-001");
        mappedAccount.setLastname("Doe");
        mappedAccount.setFirstname("John");
        mappedAccount.setEmail("john@example.com");
        mappedAccount.setCreatedBy(ADMIN_ID);
        mappedAccount.setUpdatedBy(ADMIN_ID);
        when(accountMapper.toAccount(request, userPrincipal)).thenReturn(mappedAccount);
        when(accountRepository.save(any(Account.class)))
            .thenAnswer(invocation -> invocation.getArgument(0));
        when(accountStatusMapper.toAccountStatus(any(AccountRecord.class), any(UserPrincipal.class), any(Account.class)))
            .thenReturn(new AccountStatus());
        when(accountStatusRepository.save(any(AccountStatus.class)))
            .thenAnswer(invocation -> invocation.getArgument(0));
        when(organizationalUnitAccountRepository.save(any(OrganizationalUnitAccount.class)))
            .thenAnswer(invocation -> invocation.getArgument(0));

        Account result = accountService.create(userPrincipal, request);

        assertNotNull(result);
        assertEquals("ext-001", result.getExternalId());
        assertEquals("Doe", result.getLastname());
        assertEquals("John", result.getFirstname());
        assertEquals("john@example.com", result.getEmail());
        assertEquals(ADMIN_ID, result.getCreatedBy());
        assertEquals(ADMIN_ID, result.getUpdatedBy());

        var inOrder = inOrder(rlsInterceptor, accountCreationValidator);
        inOrder.verify(rlsInterceptor).securize(userPrincipal);
        inOrder.verify(accountCreationValidator).validate(request);
    }

    @Test
    @DisplayName("Should delegate validation to accountCreationValidator")
    void testCreate_shouldCallValidator() {
        UUID ouId = UUID.randomUUID();
        var request = new AccountRecord("ext-001", "Doe", "John", "john@example.com",
            new PeriodRecord(START, null), ouId, ROLE_ID, Map.of());
        when(roleRepository.existsById(ROLE_ID)).thenReturn(true);
        when(accountMapper.toAccount(request, userPrincipal)).thenReturn(new Account());
        when(accountRepository.save(any(Account.class)))
            .thenAnswer(invocation -> invocation.getArgument(0));
        when(accountStatusMapper.toAccountStatus(any(AccountRecord.class), any(UserPrincipal.class), any(Account.class)))
            .thenReturn(new AccountStatus());
        when(accountStatusRepository.save(any(AccountStatus.class)))
            .thenAnswer(invocation -> invocation.getArgument(0));
        when(organizationalUnitAccountRepository.save(any(OrganizationalUnitAccount.class)))
            .thenAnswer(invocation -> invocation.getArgument(0));

        accountService.create(userPrincipal, request);

        verify(accountCreationValidator).validate(request);
    }

    @Test
    @DisplayName("Should not save account when validator throws")
    void testCreate_shouldNotSaveWhenValidatorThrows() {
        var request = new AccountRecord("ext-001", "Doe", "John", "john@example.com",
            new PeriodRecord(START, null), null, ROLE_ID, Map.of());
        doThrow(new ApiException(HttpStatus.BAD_REQUEST.value(),
            I18nMessage.of("error.account.creation.validity_period_start_in_past")))
            .when(accountCreationValidator).validate(request);

        ApiException ex = assertThrows(ApiException.class,
            () -> accountService.create(userPrincipal, request));

        assertEquals(400, ex.getStatusCode());
        assertEquals("error.account.creation.validity_period_start_in_past", ex.getError().key());
        verify(accountRepository, never()).save(any());
        verify(accountStatusRepository, never()).save(any());
        verify(organizationalUnitAccountRepository, never()).save(any());
    }

    @Test
    @DisplayName("Should save account status with correct accountId, createdBy and updatedBy")
    void testCreate_shouldSaveStatusWithCorrectAuditFields() {
        UUID ouId = UUID.randomUUID();
        var request = new AccountRecord("ext-001", "Doe", "John", "john@example.com",
            new PeriodRecord(START, null), ouId, ROLE_ID, Map.of());
        when(roleRepository.existsById(ROLE_ID)).thenReturn(true);
        UUID generatedId = UUID.randomUUID();
        AccountStatus mockStatus = new AccountStatus();
        when(accountMapper.toAccount(eq(request), any(UserPrincipal.class))).thenReturn(new Account());
        when(accountRepository.save(any(Account.class)))
            .thenAnswer(invocation -> {
                Account saved = invocation.getArgument(0);
                saved.setId(generatedId);
                return saved;
            });
        when(accountStatusMapper.toAccountStatus(
            eq(request), any(UserPrincipal.class), argThat(a -> generatedId.equals(a.getId()))))
            .thenReturn(mockStatus);
        when(accountStatusRepository.save(any(AccountStatus.class)))
            .thenAnswer(invocation -> invocation.getArgument(0));
        when(organizationalUnitAccountRepository.save(any(OrganizationalUnitAccount.class)))
            .thenAnswer(invocation -> invocation.getArgument(0));

        accountService.create(userPrincipal, request);

        verify(accountStatusMapper).toAccountStatus(
            eq(request), any(UserPrincipal.class), argThat(a -> generatedId.equals(a.getId())));
        verify(accountStatusRepository).save(mockStatus);
    }

    @Test
    @DisplayName("create should validate first, then persist the account, then map and persist the status — in that order")
    void testCreate_shouldRespectValidatePersistAccountMapPersistStatusOrder() {
        UUID ouId = UUID.randomUUID();
        var request = new AccountRecord("ext-002", "Doe", "John", "john2@example.com",
            new PeriodRecord(START, null), ouId, ROLE_ID, Map.of());
        when(roleRepository.existsById(ROLE_ID)).thenReturn(true);
        AccountStatus mockStatus = new AccountStatus();
        when(accountMapper.toAccount(eq(request), any(UserPrincipal.class))).thenReturn(new Account());
        when(accountStatusMapper.toAccountStatus(
            any(AccountRecord.class), any(UserPrincipal.class), any(Account.class)))
            .thenReturn(mockStatus);
        when(accountRepository.save(any(Account.class)))
            .thenAnswer(invocation -> invocation.getArgument(0));
        when(accountStatusRepository.save(any(AccountStatus.class)))
            .thenAnswer(invocation -> invocation.getArgument(0));
        when(organizationalUnitAccountRepository.save(any(OrganizationalUnitAccount.class)))
            .thenAnswer(invocation -> invocation.getArgument(0));

        accountService.create(userPrincipal, request);

        var inOrder = inOrder(accountCreationValidator, accountMapper, accountRepository,
            accountStatusMapper, accountStatusRepository);
        inOrder.verify(accountCreationValidator).validate(request);
        inOrder.verify(accountMapper).toAccount(eq(request), any(UserPrincipal.class));
        inOrder.verify(accountRepository).save(any(Account.class));
        inOrder.verify(accountStatusMapper).toAccountStatus(
            eq(request), any(UserPrincipal.class), any(Account.class));
        inOrder.verify(accountStatusRepository).save(mockStatus);
    }

    @Test
    @DisplayName("create should create organizational unit account link when organizationalUnitId is provided")
    void testCreate_shouldCreateOUAccountLinkWhenOUIdProvided() {
        UUID ouId = UUID.randomUUID();
        var request = new AccountRecord("ext-003", "Doe", "John", "john3@example.com",
            new PeriodRecord(START, null), ouId, ROLE_ID, Map.of());
        when(roleRepository.existsById(ROLE_ID)).thenReturn(true);
        UUID accountId = UUID.randomUUID();
        Account createdAccount = new Account();
        createdAccount.setId(accountId);
        AccountStatus mockStatus = new AccountStatus();

        when(accountMapper.toAccount(eq(request), any(UserPrincipal.class))).thenReturn(new Account());
        when(accountRepository.save(any(Account.class))).thenReturn(createdAccount);
        when(accountStatusMapper.toAccountStatus(
            any(AccountRecord.class), any(UserPrincipal.class), any(Account.class)))
            .thenReturn(mockStatus);
        when(accountStatusRepository.save(any(AccountStatus.class)))
            .thenAnswer(invocation -> invocation.getArgument(0));
        when(organizationalUnitAccountRepository.save(any(OrganizationalUnitAccount.class)))
            .thenAnswer(invocation -> invocation.getArgument(0));

        accountService.create(userPrincipal, request);

        verify(organizationalUnitAccountRepository).save(argThat(ouAccount ->
            ouAccount.getOrganizationalUnitId().equals(ouId) &&
                ouAccount.getAccountId().equals(accountId) &&
                ouAccount.getRoleId().equals(ROLE_ID) &&
                ouAccount.getCreatedBy().equals(ADMIN_ID) &&
                ouAccount.getUpdatedBy().equals(ADMIN_ID)
        ));
    }

    @Test
    @DisplayName("create should throw 404 and persist nothing when the functional role does not exist")
    void testCreate_shouldThrowWhenRoleDoesNotExist() {
        var request = new AccountRecord("ext-007", "Doe", "John", "john7@example.com",
            new PeriodRecord(START, null), UUID.randomUUID(), ROLE_ID, Map.of());
        when(roleRepository.existsById(ROLE_ID)).thenReturn(false);

        ApiException ex = assertThrows(ApiException.class,
            () -> accountService.create(userPrincipal, request));

        assertEquals(404, ex.getStatusCode());
        assertEquals("error.role.not_found", ex.getError().key());
        verify(accountRepository, never()).save(any());
        verify(organizationalUnitAccountRepository, never()).save(any());
    }

    @Test
    @DisplayName("create should neither check a functional role nor attach the account without organizational unit")
    void testCreate_shouldNotAttachAccountWithoutOrganizationalUnit() {
        var request = new AccountRecord("ext-008", "Doe", "John", "john8@example.com",
            new PeriodRecord(START, null), null, null, Map.of());
        Account createdAccount = new Account();
        createdAccount.setId(UUID.randomUUID());

        when(accountMapper.toAccount(eq(request), any(UserPrincipal.class))).thenReturn(new Account());
        when(accountRepository.save(any(Account.class))).thenReturn(createdAccount);
        when(accountStatusMapper.toAccountStatus(
            any(AccountRecord.class), any(UserPrincipal.class), any(Account.class)))
            .thenReturn(new AccountStatus());

        Account result = accountService.create(userPrincipal, request);

        assertEquals(createdAccount, result);
        verify(accountStatusRepository).save(any(AccountStatus.class));
        verify(roleRepository, never()).existsById(any());
        verify(organizationalUnitAccountRepository, never()).save(any());
    }

    @Test
    @DisplayName("create should attach the account without functional role when only the organizational unit is given")
    void testCreate_shouldAttachAccountWithoutFunctionalRole() {
        UUID ouId = UUID.randomUUID();
        UUID accountId = UUID.randomUUID();
        var request = new AccountRecord("ext-009", "Doe", "John", "john9@example.com",
            new PeriodRecord(START, null), ouId, null, Map.of());
        Account createdAccount = new Account();
        createdAccount.setId(accountId);

        when(accountMapper.toAccount(eq(request), any(UserPrincipal.class))).thenReturn(new Account());
        when(accountRepository.save(any(Account.class))).thenReturn(createdAccount);
        when(accountStatusMapper.toAccountStatus(
            any(AccountRecord.class), any(UserPrincipal.class), any(Account.class)))
            .thenReturn(new AccountStatus());

        accountService.create(userPrincipal, request);

        verify(roleRepository, never()).existsById(any());
        verify(organizationalUnitAccountRepository).save(argThat(ouAccount ->
            ouAccount.getOrganizationalUnitId().equals(ouId)
                && ouAccount.getAccountId().equals(accountId)
                && ouAccount.getRoleId() == null
        ));
    }

    @Test
    @DisplayName("create should respect order: validate, persist account, map status, persist status, then create OU link")
    void testCreate_shouldRespectOrderIncludingOULinkCreation() {
        UUID ouId = UUID.randomUUID();
        UUID accountId = UUID.randomUUID();
        var request = new AccountRecord("ext-006", "Doe", "John", "john6@example.com",
            new PeriodRecord(START, null), ouId, ROLE_ID, Map.of());
        when(roleRepository.existsById(ROLE_ID)).thenReturn(true);
        Account createdAccount = new Account();
        createdAccount.setId(accountId);
        AccountStatus mockStatus = new AccountStatus();

        when(accountMapper.toAccount(eq(request), any(UserPrincipal.class))).thenReturn(new Account());
        when(accountRepository.save(any(Account.class))).thenReturn(createdAccount);
        when(accountStatusMapper.toAccountStatus(
            any(AccountRecord.class), any(UserPrincipal.class), any(Account.class)))
            .thenReturn(mockStatus);
        when(accountStatusRepository.save(any(AccountStatus.class)))
            .thenAnswer(invocation -> invocation.getArgument(0));
        when(organizationalUnitAccountRepository.save(any(OrganizationalUnitAccount.class)))
            .thenAnswer(invocation -> invocation.getArgument(0));

        accountService.create(userPrincipal, request);

        var inOrder = inOrder(accountCreationValidator, accountRepository,
            accountStatusRepository, organizationalUnitAccountRepository);
        inOrder.verify(accountCreationValidator).validate(request);
        inOrder.verify(accountRepository).save(any(Account.class));
        inOrder.verify(accountStatusRepository).save(mockStatus);
        inOrder.verify(organizationalUnitAccountRepository).save(any(OrganizationalUnitAccount.class));
    }

    @Test
    @DisplayName("Should call repository with specification and pageable")
    void testFindAll_shouldDelegateToRepository() {
        var pageable = PageRequest.of(0, 10);
        var entity = new AccountDistinctView();
        var filters = new AccountViewQueryFilterDto();
        when(executor.findDistinctPageEntities(
            ArgumentMatchers.any(),
            ArgumentMatchers.any(),
            ArgumentMatchers.any(),
            ArgumentMatchers.any()))
            .thenReturn(new PageImpl<>(List.of(entity)));

        Page<AccountDistinctView> result = accountService.findAll(userPrincipal, filters, pageable);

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
    @DisplayName("Should delegate organizational units listing to the account organizational unit view repository")
    void testFindAllOrganizationalUnits_shouldDelegateToRepository() {
        var pageable = PageRequest.of(0, 10);
        var entity = AccountOrganizationalUnitView.builder()
            .id(UUID.randomUUID())
            .accountId(UUID.randomUUID())
            .name("Headquarters")
            .type("DIVISION")
            .build();
        var filters = new AccountOrganizationalUnitViewQueryFilterDto();
        when(accountOrganizationalUnitViewRepository.findAll(
            ArgumentMatchers.<Specification<AccountOrganizationalUnitView>>any(),
            ArgumentMatchers.any(Pageable.class)))
            .thenReturn(new PageImpl<>(List.of(entity)));

        Page<AccountOrganizationalUnitView> result =
            accountService.findAllOrganizationalUnits(userPrincipal, filters, pageable);

        assertNotNull(result);
        assertEquals(1, result.getTotalElements());
        assertEquals(entity.getId(), result.getContent().getFirst().getId());
        verify(accountOrganizationalUnitViewRepository).findAll(
            ArgumentMatchers.<Specification<AccountOrganizationalUnitView>>any(),
            ArgumentMatchers.any(Pageable.class));

        var inOrder = inOrder(rlsInterceptor, accountOrganizationalUnitViewRepository);
        inOrder.verify(rlsInterceptor).securize(userPrincipal);
        inOrder.verify(accountOrganizationalUnitViewRepository).findAll(
            ArgumentMatchers.<Specification<AccountOrganizationalUnitView>>any(), ArgumentMatchers.any(Pageable.class));
    }

    @Test
    @DisplayName("Should delegate groups listing to the account group view repository")
    void testFindAllGroups_shouldDelegateToRepository() {
        var pageable = PageRequest.of(0, 10);
        var entity = AccountGroupView.builder()
            .id(UUID.randomUUID())
            .accountId(UUID.randomUUID())
            .code("developers")
            .name("Developers")
            .build();
        var filters = new AccountGroupViewQueryFilterDto();
        when(accountGroupViewRepository.findAll(
            ArgumentMatchers.<Specification<AccountGroupView>>any(),
            ArgumentMatchers.any(Pageable.class)))
            .thenReturn(new PageImpl<>(List.of(entity)));

        Page<AccountGroupView> result = accountService.findAllGroups(userPrincipal, filters, pageable);

        assertNotNull(result);
        assertEquals(1, result.getTotalElements());
        assertEquals(entity.getId(), result.getContent().getFirst().getId());
        verify(accountGroupViewRepository).findAll(
            ArgumentMatchers.<Specification<AccountGroupView>>any(),
            ArgumentMatchers.any(Pageable.class));

        var inOrder = inOrder(rlsInterceptor, accountGroupViewRepository);
        inOrder.verify(rlsInterceptor).securize(userPrincipal);
        inOrder.verify(accountGroupViewRepository).findAll(
            ArgumentMatchers.<Specification<AccountGroupView>>any(), ArgumentMatchers.any(Pageable.class));
    }

    @Test
    @DisplayName("Should not throw when the account exists")
    void testExistsById_shouldNotThrowWhenAccountExists() {
        UUID id = UUID.randomUUID();
        when(accountRepository.existsById(id)).thenReturn(true);

        assertDoesNotThrow(() -> accountService.existsById(userPrincipal, id));

        var inOrder = inOrder(rlsInterceptor, accountRepository);
        inOrder.verify(rlsInterceptor).securize(userPrincipal);
        inOrder.verify(accountRepository).existsById(id);
        verify(accountRepository, never()).accountExists(any());
    }

    @Test
    @DisplayName("Should throw 404 when the account does not exist or the caller cannot read it")
    void testExistsById_shouldThrow404WhenAccountDoesNotExist() {
        UUID id = UUID.randomUUID();
        when(accountRepository.existsById(id)).thenReturn(false);

        var exception = assertThrows(ApiException.class,
            () -> accountService.existsById(userPrincipal, id));

        assertEquals(404, exception.getStatusCode());
        assertEquals("error.account.not_found", exception.getError().key());
    }

    @Test
    @DisplayName("existsAsReference should not throw, without the search check, when the caller reads the account")
    void testExistsAsReference_shouldNotThrowWhenTheCallerReadsTheAccount() {
        UUID id = UUID.randomUUID();
        when(accountRepository.existsById(id)).thenReturn(true);

        assertDoesNotThrow(() -> accountService.existsAsReference(userPrincipal, id));

        var inOrder = inOrder(rlsInterceptor, accountRepository);
        inOrder.verify(rlsInterceptor).securize(userPrincipal);
        inOrder.verify(accountRepository).existsById(id);
        verify(accountRepository, never()).accountExists(any());
    }

    @Test
    @DisplayName("existsAsReference should not throw when row-level security hides the account from a caller who may "
        + "search accounts")
    void testExistsAsReference_shouldNotThrowWhenTheAccountIsHiddenFromASearcher() {
        UUID id = UUID.randomUUID();
        when(accountRepository.existsById(id)).thenReturn(false);
        when(accountRepository.accountExists(id)).thenReturn(true);

        assertDoesNotThrow(() -> accountService.existsAsReference(userPrincipal, id));

        var inOrder = inOrder(rlsInterceptor, accountRepository);
        inOrder.verify(rlsInterceptor).securize(userPrincipal);
        inOrder.verify(accountRepository).existsById(id);
        inOrder.verify(accountRepository).accountExists(id);
    }

    @Test
    @DisplayName("existsAsReference should throw 404 when the account does not exist, or the caller can neither read "
        + "nor search it")
    void testExistsAsReference_shouldThrow404WhenAccountDoesNotExist() {
        UUID id = UUID.randomUUID();
        when(accountRepository.existsById(id)).thenReturn(false);
        when(accountRepository.accountExists(id)).thenReturn(false);

        var exception = assertThrows(ApiException.class,
            () -> accountService.existsAsReference(userPrincipal, id));

        assertEquals(404, exception.getStatusCode());
        assertEquals("error.account.not_found", exception.getError().key());
    }

    @Test
    @DisplayName("search should trim the term, check that the caller can search, then return the page of accounts "
        + "found")
    void testSearch_shouldReturnTheAccountsFound() {
        var pageable = PageRequest.of(1, 20);
        Page<AccountSearchResultProjection> page = new PageImpl<>(List.of(mock(AccountSearchResultProjection.class)));
        allowSearch();
        when(accountRepository.search("doe", pageable)).thenReturn(page);

        assertEquals(page, accountService.search(userPrincipal, "  doe ", pageable));

        var inOrder = inOrder(userPermissionService, rlsInterceptor, accountRepository);
        inOrder.verify(userPermissionService).findByUser(userPrincipal);
        inOrder.verify(rlsInterceptor).securize(userPrincipal);
        inOrder.verify(accountRepository).search("doe", pageable);
    }

    @ParameterizedTest
    @NullSource
    @ValueSource(strings = {"", "   "})
    @DisplayName("search should search all the accounts when the term is missing, empty or only spaces")
    void testSearch_shouldSearchAllTheAccountsWithoutTerm(final String term) {
        var pageable = PageRequest.of(0, 10);
        allowSearch();

        assertDoesNotThrow(() -> accountService.search(userPrincipal, term, pageable));

        verify(accountRepository).search(null, pageable);
    }

    @Test
    @DisplayName("search should ignore the sort asked by the caller: the accounts are always sorted by last name, "
        + "first name, then email")
    void testSearch_shouldIgnoreTheSortOfTheCaller() {
        allowSearch();

        accountService.search(userPrincipal, "doe", PageRequest.of(2, 5, Sort.by("email")));

        verify(accountRepository).search("doe", PageRequest.of(2, 5));
    }

    @ParameterizedTest
    @MethodSource("searchingPermissions")
    @DisplayName("search should let the SUPER_ADMIN, the administrators manager, the accounts, organizational units, "
        + "groups and applications administrators and the managers search accounts")
    void testSearch_shouldLetTheCallersWhoNameAccountsSearch(final UserPermissionsDTO permissions) {
        when(userPermissionService.findByUser(userPrincipal)).thenReturn(permissions);

        assertDoesNotThrow(() -> accountService.search(userPrincipal, "doe", PageRequest.of(0, 10)));

        verify(accountRepository).search("doe", PageRequest.of(0, 10));
    }

    static Stream<UserPermissionsDTO> searchingPermissions() {
        return Stream.of(
            UserPermissionsDTO.builder().superAdmin(true).build(),
            UserPermissionsDTO.builder().globalRoles(List.of("ADMINISTRATORS_MANAGER")).build(),
            UserPermissionsDTO.builder().globalRoles(List.of("ACCOUNTS_ADMIN")).build(),
            UserPermissionsDTO.builder().globalRoles(List.of("ORGANIZATIONAL_UNITS_ADMIN")).build(),
            UserPermissionsDTO.builder().globalRoles(List.of("GROUPS_ADMIN")).build(),
            UserPermissionsDTO.builder().globalRoles(List.of("APPLICATIONS_AUDITOR", "APPLICATIONS_ADMIN")).build(),
            UserPermissionsDTO.builder().organizationalUnitIds(List.of(UUID.randomUUID())).build(),
            UserPermissionsDTO.builder().groupIds(List.of(UUID.randomUUID())).build(),
            UserPermissionsDTO.builder().applicationIds(List.of(UUID.randomUUID())).build()
        );
    }

    static Stream<UserPermissionsDTO> nonSearchingPermissions() {
        return Stream.of(
            UserPermissionsDTO.builder().build(),
            UserPermissionsDTO.builder().globalRoles(List.of("ACCOUNTS_AUDITOR", "ORGANIZATIONAL_UNITS_AUDITOR",
                "GROUPS_AUDITOR", "ROLES_AUDITOR", "APPLICATIONS_AUDITOR")).build(),
            // The roles administrators attach no account and name no manager.
            UserPermissionsDTO.builder().globalRoles(List.of("ROLES_ADMIN")).build()
        );
    }

    private void allowSearch() {
        when(userPermissionService.findByUser(userPrincipal))
            .thenReturn(UserPermissionsDTO.builder().globalRoles(List.of("ACCOUNTS_ADMIN")).build());
    }

    @ParameterizedTest
    @ValueSource(ints = {2, 100})
    @DisplayName("search should accept a term of 2 and of 100 characters")
    void testSearch_shouldAcceptTheBounds(final int length) {
        var term = "a".repeat(length);
        allowSearch();

        assertDoesNotThrow(() -> accountService.search(userPrincipal, " " + term + " ", PageRequest.of(0, 10)));

        verify(accountRepository).search(term, PageRequest.of(0, 10));
    }

    @ParameterizedTest
    @ValueSource(strings = {"a", " a "})
    @DisplayName("search should throw 400, before any query, when the term holds a single character once trimmed")
    void testSearch_shouldThrow400WhenTheTermIsTooShort(final String term) {
        var exception = assertThrows(ApiException.class,
            () -> accountService.search(userPrincipal, term, PageRequest.of(0, 10)));

        assertEquals(400, exception.getStatusCode());
        assertEquals("error.account.search.term_length", exception.getError().key());
        assertEquals(Map.of("min", 2, "max", 100), exception.getError().context());
        verifyNoInteractions(accountRepository);
    }

    @Test
    @DisplayName("search should throw 400, before any query, when the trimmed term holds 101 characters")
    void testSearch_shouldThrow400WhenTheTermIsTooLong() {
        var exception = assertThrows(ApiException.class,
            () -> accountService.search(userPrincipal, " " + "a".repeat(101) + " ", PageRequest.of(0, 10)));

        assertEquals(400, exception.getStatusCode());
        assertEquals("error.account.search.term_length", exception.getError().key());
        verifyNoInteractions(accountRepository);
    }

    @ParameterizedTest
    @ValueSource(strings = {"ab\u0000", "a\tb", "a\u007fb", "\t\n", "ab\n"})
    @DisplayName("search should throw 400, before any query, when the term holds a control character")
    void testSearch_shouldThrow400WhenTheTermHoldsAControlCharacter(final String term) {
        var exception = assertThrows(ApiException.class,
            () -> accountService.search(userPrincipal, term, PageRequest.of(0, 10)));

        assertEquals(400, exception.getStatusCode());
        assertEquals("error.account.search.term_control_character", exception.getError().key());
        verifyNoInteractions(accountRepository);
    }

    @Test
    @DisplayName("search should count the characters of the term, not their UTF-16 units")
    void testSearch_shouldCountCharactersNotUtf16Units() {
        var emoji = "\uD83D\uDE00";
        var pageable = PageRequest.of(0, 10);
        var exception = assertThrows(ApiException.class, () -> accountService.search(userPrincipal, emoji, pageable));
        assertEquals("error.account.search.term_length", exception.getError().key());

        allowSearch();
        assertDoesNotThrow(() -> accountService.search(userPrincipal, emoji.repeat(100), pageable));
        verify(accountRepository).search(emoji.repeat(100), pageable);
    }

    @ParameterizedTest
    @MethodSource("nonSearchingPermissions")
    @DisplayName("search should throw 403 without searching when the caller is neither the SUPER_ADMIN, the "
        + "administrators manager, an accounts, organizational units, groups or applications administrator nor a "
        + "manager")
    void testSearch_shouldThrow403WhenTheCallerCannotSearch(final UserPermissionsDTO permissions) {
        when(userPermissionService.findByUser(userPrincipal)).thenReturn(permissions);

        var exception = assertThrows(ApiException.class,
            () -> accountService.search(userPrincipal, "doe", PageRequest.of(0, 10)));

        assertEquals(403, exception.getStatusCode());
        assertEquals("error.access.denied", exception.getError().key());
        verify(accountRepository, never()).search(any(), any());
    }

    @Test
    @DisplayName("ensureChangeable should check that the account exists, then lock it for update")
    void testEnsureChangeable_shouldLockTheAccountForUpdate() {
        UUID id = UUID.randomUUID();
        when(accountRepository.existsById(id)).thenReturn(true);
        when(accountRepository.findForUpdateById(id)).thenReturn(Optional.of(new Account()));

        assertDoesNotThrow(() -> accountService.ensureChangeable(userPrincipal, id));

        var inOrder = inOrder(rlsInterceptor, accountRepository);
        inOrder.verify(rlsInterceptor, times(2)).securize(userPrincipal);
        inOrder.verify(accountRepository).existsById(id);
        inOrder.verify(accountRepository).findForUpdateById(id);
    }

    @Test
    @DisplayName("ensureChangeable should throw 404 without locking when the caller cannot read the account")
    void testEnsureChangeable_shouldThrow404WhenAccountNotReadable() {
        UUID id = UUID.randomUUID();
        when(accountRepository.existsById(id)).thenReturn(false);

        var exception = assertThrows(ApiException.class, () -> accountService.ensureChangeable(userPrincipal, id));

        assertEquals(404, exception.getStatusCode());
        assertEquals("error.account.not_found", exception.getError().key());
        verify(accountRepository, never()).findForUpdateById(any());
    }

    @Test
    @DisplayName("ensureChangeable should throw 403 when the caller can read the account but not change it")
    void testEnsureChangeable_shouldThrow403WhenAccountNotChangeable() {
        UUID id = UUID.randomUUID();
        when(accountRepository.existsById(id)).thenReturn(true);
        when(accountRepository.findForUpdateById(id)).thenReturn(Optional.empty());

        var exception = assertThrows(ApiException.class, () -> accountService.ensureChangeable(userPrincipal, id));

        assertEquals(403, exception.getStatusCode());
        assertEquals("error.access.denied", exception.getError().key());
    }

    @Test
    @DisplayName("Should return account when found by ID")
    void testFindById_shouldReturnAccountWhenFound() {
        UUID id = UUID.randomUUID();
        var entity = new AccountDistinctView();
        entity.setId(id);
        when(accountDistinctViewRepository.findFirstById(id)).thenReturn(Optional.of(entity));

        AccountDistinctView result = accountService.findById(userPrincipal, id);

        assertNotNull(result);
        assertEquals(id, result.getId());

        var inOrder = inOrder(rlsInterceptor, accountDistinctViewRepository);
        inOrder.verify(rlsInterceptor).securize(userPrincipal);
        inOrder.verify(accountDistinctViewRepository).findFirstById(id);
    }

    @Test
    @DisplayName("Should throw ApiException 404 when account not found")
    void testFindById_shouldThrow404WhenNotFound() {
        UUID id = UUID.randomUUID();
        when(accountDistinctViewRepository.findFirstById(id)).thenReturn(Optional.empty());

        ApiException exception = assertThrows(ApiException.class,
            () -> accountService.findById(userPrincipal, id));

        assertEquals(404, exception.getStatusCode());
        assertEquals("error.account.not_found", exception.getError().key());
    }

    @Test
    @DisplayName("update should apply the editable fields, save and return the refreshed view")
    void testUpdate_shouldApplyFieldsSaveAndReturnView() {
        UUID id = UUID.randomUUID();
        var existing = new Account();
        existing.setId(id);
        var view = new AccountDistinctView();
        view.setId(id);
        var record = new AccountUpdateRecord("Smith", "Jane", "jane@example.com", null);

        when(accountRepository.findById(id)).thenReturn(Optional.of(existing));
        when(accountRepository.findAccountByEmail(record.email())).thenReturn(Optional.of(existing));
        when(accountRepository.saveAndFlush(existing)).thenReturn(existing);
        when(accountDistinctViewRepository.findFirstById(id)).thenReturn(Optional.of(view));

        AccountDistinctView result = accountService.update(userPrincipal, id, record);

        assertSame(view, result);
        verify(accountMapper).applyUpdate(existing, record, ADMIN_ID);
        verify(accountRepository).saveAndFlush(existing);

        var inOrder = inOrder(rlsInterceptor, accountRepository);
        inOrder.verify(rlsInterceptor).securize(userPrincipal);
        inOrder.verify(accountRepository).findById(id);
    }

    @Test
    @DisplayName("update should throw 400 when the email is already used by another account")
    void testUpdate_shouldThrow400WhenEmailUsedByAnotherAccount() {
        UUID id = UUID.randomUUID();
        var existing = new Account();
        existing.setId(id);
        var other = new Account();
        other.setId(UUID.randomUUID());
        var record = new AccountUpdateRecord("Smith", "Jane", "jane@example.com", null);

        when(accountRepository.findById(id)).thenReturn(Optional.of(existing));
        when(accountRepository.findAccountByEmail("jane@example.com")).thenReturn(Optional.of(other));

        ApiException exception = assertThrows(ApiException.class,
            () -> accountService.update(userPrincipal, id, record));

        assertEquals(400, exception.getStatusCode());
        assertEquals("error.account.email_already_used", exception.getError().key());
    }

    @Test
    @DisplayName("update should throw 400 when the email is used by an account that the caller cannot read")
    void testUpdate_shouldThrow400WhenEmailUniqueConstraintIsViolated() {
        UUID id = UUID.randomUUID();
        var existing = new Account();
        existing.setId(id);
        var record = new AccountUpdateRecord("Smith", "Jane", "jane@example.com", null);
        var sqlException = new SQLException(
            "duplicate key value violates unique constraint \"accounts_email_key\"", "23505");

        when(accountRepository.findById(id)).thenReturn(Optional.of(existing));
        when(accountRepository.findAccountByEmail("jane@example.com")).thenReturn(Optional.empty());
        doThrow(new DataIntegrityViolationException("duplicate",
            new ConstraintViolationException("could not execute statement", sqlException, "accounts_email_key")))
            .when(accountRepository).saveAndFlush(existing);

        ApiException exception = assertThrows(ApiException.class,
            () -> accountService.update(userPrincipal, id, record));

        assertEquals(400, exception.getStatusCode());
        assertEquals("error.account.email_already_used", exception.getError().key());
    }

    @Test
    @DisplayName("update should rethrow a data integrity violation that is not a unique violation")
    void testUpdate_shouldRethrowViolationThatIsNotUnique() {
        UUID id = UUID.randomUUID();
        var existing = new Account();
        existing.setId(id);
        var record = new AccountUpdateRecord("Smith", "Jane", "jane@example.com", null);
        var sqlException = new SQLException(
            "insert or update on table \"accounts\" violates foreign key constraint \"accounts_updated_by_fkey\"",
            "23503");
        var violation = new DataIntegrityViolationException("foreign key",
            new ConstraintViolationException("could not execute statement", sqlException, "accounts_updated_by_fkey"));

        when(accountRepository.findById(id)).thenReturn(Optional.of(existing));
        when(accountRepository.findAccountByEmail("jane@example.com")).thenReturn(Optional.empty());
        doThrow(violation).when(accountRepository).saveAndFlush(existing);

        var exception = assertThrows(DataIntegrityViolationException.class,
            () -> accountService.update(userPrincipal, id, record));

        assertSame(violation, exception);
    }

    @Test
    @DisplayName("update should throw 404 when the account does not exist")
    void testUpdate_shouldThrow404WhenAccountNotFound() {
        UUID id = UUID.randomUUID();
        var record = new AccountUpdateRecord("Smith", "Jane", "jane@example.com", null);
        when(accountRepository.findById(id)).thenReturn(Optional.empty());

        ApiException exception = assertThrows(ApiException.class,
            () -> accountService.update(userPrincipal, id, record));

        assertEquals(404, exception.getStatusCode());
        assertEquals("error.account.not_found", exception.getError().key());
    }

    @Test
    @DisplayName("Should delete account when it exists")
    void testDeleteById_shouldDeleteWhenFound() {
        UUID id = UUID.randomUUID();
        var entity = new AccountDistinctView();
        entity.setId(id);
        when(accountDistinctViewRepository.findFirstById(id)).thenReturn(Optional.of(entity));

        accountService.deleteById(userPrincipal, id);

        verify(accountRepository).deleteById(id);

        var inOrder = inOrder(rlsInterceptor, accountDistinctViewRepository);
        inOrder.verify(rlsInterceptor, times(2)).securize(userPrincipal);
        inOrder.verify(accountDistinctViewRepository).findFirstById(id);
    }

    @Test
    @DisplayName("Should throw ApiException 404 when deleting non-existent account")
    void testDeleteById_shouldThrow404WhenNotFound() {
        UUID id = UUID.randomUUID();
        when(accountDistinctViewRepository.findFirstById(id)).thenReturn(Optional.empty());

        ApiException exception = assertThrows(ApiException.class,
            () -> accountService.deleteById(userPrincipal, id));

        assertEquals(404, exception.getStatusCode());
        assertEquals("error.account.not_found", exception.getError().key());
        verify(accountRepository, never()).deleteById(any());
    }

    @Test
    @DisplayName("Should get account by external identifier, compared as is")
    void testGetAccountByExternalId_shouldReturnOptional() {
        UUID id = UUID.randomUUID();
        var entity = new Account();
        entity.setId(id);
        when(accountRepository.findAccountByExternalId("User-Sub")).thenReturn(Optional.of(entity));

        var account = accountService.getAccountByExternalId("User-Sub");

        assertTrue(account.isPresent());
        assertEquals(entity, account.get());
        verify(accountRepository).findAccountByExternalId("User-Sub");

        var inOrder = inOrder(rlsInterceptor, accountRepository);
        inOrder.verify(rlsInterceptor).securizeAsSystem();
        inOrder.verify(accountRepository).findAccountByExternalId("User-Sub");
    }

    @Test
    @DisplayName("Should get empty account on blank external identifier")
    void testGetAccountByExternalId_shouldReturnOptionalOnBlank() {
        assertTrue(accountService.getAccountByExternalId(null).isEmpty());
        assertTrue(accountService.getAccountByExternalId("").isEmpty());
        assertTrue(accountService.getAccountByExternalId("  ").isEmpty());
        verify(accountRepository, never()).findAccountByExternalId(any());
        verify(rlsInterceptor, never()).securizeAsSystem();
    }

    @Test
    @DisplayName("getAccountByExternalId should run in its own read-only transaction")
    void testGetAccountByExternalId_shouldRunInItsOwnTransaction() throws NoSuchMethodException {
        var method = AccountServiceImpl.class.getMethod("getAccountByExternalId", String.class);

        // Resolved as the transactional proxy does: the full access of securizeAsSystem() must never reach the
        // rest of a calling transaction.
        var attribute = new AnnotationTransactionAttributeSource()
            .getTransactionAttribute(method, AccountServiceImpl.class);

        assertNotNull(attribute);
        assertEquals(TransactionDefinition.PROPAGATION_REQUIRES_NEW, attribute.getPropagationBehavior());
        assertTrue(attribute.isReadOnly());
    }

    @Test
    @DisplayName("suspend should throw 404 when account not found")
    void testSuspend_shouldThrow404WhenAccountNotFound() {
        UUID id = UUID.randomUUID();
        var record = new AccountSuspensionRecord(
            new PeriodRecord(START, null), "REASON", "SUBREASON", "comment");

        when(accountRepository.existsById(id)).thenReturn(false);

        ApiException ex = assertThrows(ApiException.class,
            () -> accountService.suspend(userPrincipal, id, record));

        assertEquals(404, ex.getStatusCode());
        assertEquals("error.account.not_found", ex.getError().key());
        verify(accountSuspensionValidator, never()).validate(any(), any(), any());
        verify(accountStatusRepository, never()).saveAndFlush(any());
    }

    @Test
    @DisplayName("suspend should throw 404 when account status row does not exist")
    void testSuspend_shouldThrow404WhenStatusNotFound() {
        UUID id = UUID.randomUUID();
        var record = new AccountSuspensionRecord(
            new PeriodRecord(START, null), "REASON", "SUBREASON", "comment");

        when(accountRepository.existsById(id)).thenReturn(true);
        when(accountStatusRepository.findByAccountId(id)).thenReturn(Optional.empty());

        ApiException ex = assertThrows(ApiException.class,
            () -> accountService.suspend(userPrincipal, id, record));

        assertEquals(404, ex.getStatusCode());
        assertEquals("error.account.status.not_found", ex.getError().key());
        verify(accountSuspensionValidator, never()).validate(any(), any(), any());
        verify(accountStatusRepository, never()).saveAndFlush(any());
    }

    @Test
    @DisplayName("suspend should propagate the exception thrown by the suspension validator")
    void testSuspend_shouldPropagateValidatorFailure() {
        UUID id = UUID.randomUUID();
        var existing = new AccountStatus();
        var record = new AccountSuspensionRecord(
            new PeriodRecord(START, null), "REASON", "SUBREASON", "comment");

        when(accountRepository.existsById(id)).thenReturn(true);
        when(accountStatusRepository.findByAccountId(id)).thenReturn(Optional.of(existing));
        doThrow(new ApiException(HttpStatus.BAD_REQUEST.value(),
            I18nMessage.of("error.account.status.suspension_start_in_past",
                Map.of("id", id.toString()))))
            .when(accountSuspensionValidator).validate(eq(existing), eq(record), eq(id));

        ApiException ex = assertThrows(ApiException.class,
            () -> accountService.suspend(userPrincipal, id, record));

        assertEquals(400, ex.getStatusCode());
        assertEquals("error.account.status.suspension_start_in_past", ex.getError().key());
        verify(accountStatusRepository, never()).saveAndFlush(any());
    }

    @Test
    @DisplayName("suspend should apply suspension fields, save and return the refreshed view")
    void testSuspend_shouldApplyFieldsSaveAndReturnView() {
        UUID id = UUID.randomUUID();
        var view = new AccountDistinctView();
        view.setId(id);
        var existing = new AccountStatus();
        var record = new AccountSuspensionRecord(
            new PeriodRecord(START, null), "REASON", "SUBREASON", "comment");

        when(accountRepository.existsById(id)).thenReturn(true);
        when(accountStatusRepository.findByAccountId(id)).thenReturn(Optional.of(existing));
        when(accountStatusRepository.saveAndFlush(existing)).thenReturn(existing);
        when(accountDistinctViewRepository.findFirstById(id)).thenReturn(Optional.of(view));

        AccountDistinctView result = accountService.suspend(userPrincipal, id, record);

        assertSame(view, result);
        assertEquals("REASON", existing.getSuspensionReason());
        assertEquals("SUBREASON", existing.getSuspensionSubreason());
        assertEquals("comment", existing.getSuspensionComment());
        assertEquals(ADMIN_ID, existing.getUpdatedBy());
        verify(accountSuspensionValidator).validate(existing, record, id);
        verify(accountStatusRepository).saveAndFlush(existing);

        var inOrder = inOrder(rlsInterceptor, accountRepository);
        inOrder.verify(rlsInterceptor).securize(userPrincipal);
        inOrder.verify(accountRepository).existsById(id);
    }

    @Test
    @DisplayName("deactivate should throw 404 when account not found")
    void testDeactivate_shouldThrow404WhenAccountNotFound() {
        UUID id = UUID.randomUUID();
        var record = new AccountDeactivationRecord(START, "REASON", "SUBREASON", "comment");

        when(accountRepository.existsById(id)).thenReturn(false);

        ApiException ex = assertThrows(ApiException.class,
            () -> accountService.deactivate(userPrincipal, id, record));

        assertEquals(404, ex.getStatusCode());
        assertEquals("error.account.not_found", ex.getError().key());
        verify(accountDeactivationValidator, never()).validate(any(), any(), any());
        verify(accountStatusRepository, never()).saveAndFlush(any());
    }

    @Test
    @DisplayName("deactivate should throw 404 when account status row does not exist")
    void testDeactivate_shouldThrow404WhenStatusNotFound() {
        UUID id = UUID.randomUUID();
        var record = new AccountDeactivationRecord(START, "REASON", "SUBREASON", "comment");

        when(accountRepository.existsById(id)).thenReturn(true);
        when(accountStatusRepository.findByAccountId(id)).thenReturn(Optional.empty());

        ApiException ex = assertThrows(ApiException.class,
            () -> accountService.deactivate(userPrincipal, id, record));

        assertEquals(404, ex.getStatusCode());
        assertEquals("error.account.status.not_found", ex.getError().key());
        verify(accountDeactivationValidator, never()).validate(any(), any(), any());
        verify(accountStatusRepository, never()).saveAndFlush(any());
    }

    @Test
    @DisplayName("deactivate should propagate the exception thrown by the deactivation validator")
    void testDeactivate_shouldPropagateValidatorFailure() {
        UUID id = UUID.randomUUID();
        var existing = new AccountStatus();
        var record = new AccountDeactivationRecord(START, "REASON", "SUBREASON", "comment");

        when(accountRepository.existsById(id)).thenReturn(true);
        when(accountStatusRepository.findByAccountId(id)).thenReturn(Optional.of(existing));
        doThrow(new ApiException(HttpStatus.BAD_REQUEST.value(),
            I18nMessage.of("error.account.status.deactivation_in_past",
                Map.of("id", id.toString()))))
            .when(accountDeactivationValidator).validate(eq(existing), eq(record), eq(id));

        ApiException ex = assertThrows(ApiException.class,
            () -> accountService.deactivate(userPrincipal, id, record));

        assertEquals(400, ex.getStatusCode());
        assertEquals("error.account.status.deactivation_in_past", ex.getError().key());
        verify(accountStatusRepository, never()).saveAndFlush(any());
    }

    @Test
    @DisplayName("deactivate should set validity end to deactivationAt, save and return the refreshed view")
    void testDeactivate_shouldApplyFieldsSaveAndReturnView() {
        UUID id = UUID.randomUUID();
        var view = new AccountDistinctView();
        view.setId(id);
        var existing = new AccountStatus();
        existing.setValidityPeriod(commonMapper.toRange(new PeriodRecord(START, null)));
        OffsetDateTime deactivationAt = START.plusYears(1);
        var record = new AccountDeactivationRecord(deactivationAt, "REASON", "SUBREASON", "comment");

        when(accountRepository.existsById(id)).thenReturn(true);
        when(accountStatusRepository.findByAccountId(id)).thenReturn(Optional.of(existing));
        when(accountStatusRepository.saveAndFlush(existing)).thenReturn(existing);
        when(accountDistinctViewRepository.findFirstById(id)).thenReturn(Optional.of(view));

        AccountDistinctView result = accountService.deactivate(userPrincipal, id, record);

        assertSame(view, result);
        assertEquals(START, commonMapper.startOf(existing.getValidityPeriod()));
        assertEquals(deactivationAt, commonMapper.endOf(existing.getValidityPeriod()));
        assertEquals("REASON", existing.getDeactivationReason());
        assertEquals("SUBREASON", existing.getDeactivationSubreason());
        assertEquals("comment", existing.getDeactivationComment());
        assertEquals(ADMIN_ID, existing.getUpdatedBy());
        verify(accountDeactivationValidator).validate(existing, record, id);
        verify(accountStatusRepository).saveAndFlush(existing);

        var inOrder = inOrder(rlsInterceptor, accountRepository);
        inOrder.verify(rlsInterceptor).securize(userPrincipal);
        inOrder.verify(accountRepository).existsById(id);
    }

    @Test
    @DisplayName("reactivate should throw 404 when account not found")
    void testReactivate_shouldThrow404WhenAccountNotFound() {
        UUID id = UUID.randomUUID();
        var record = new AccountReactivationRecord("comment", null);

        when(accountRepository.existsById(id)).thenReturn(false);

        ApiException ex = assertThrows(ApiException.class,
            () -> accountService.reactivate(userPrincipal, id, record));

        assertEquals(404, ex.getStatusCode());
        assertEquals("error.account.not_found", ex.getError().key());
        verify(accountReactivationValidator, never()).validate(any(), any(), any());
        verify(accountStatusRepository, never()).saveAndFlush(any());
    }

    @Test
    @DisplayName("reactivate should throw 404 when account status row does not exist")
    void testReactivate_shouldThrow404WhenStatusNotFound() {
        UUID id = UUID.randomUUID();
        var record = new AccountReactivationRecord("comment", null);

        when(accountRepository.existsById(id)).thenReturn(true);
        when(accountStatusRepository.findByAccountId(id)).thenReturn(Optional.empty());

        ApiException ex = assertThrows(ApiException.class,
            () -> accountService.reactivate(userPrincipal, id, record));

        assertEquals(404, ex.getStatusCode());
        assertEquals("error.account.status.not_found", ex.getError().key());
        verify(accountReactivationValidator, never()).validate(any(), any(), any());
        verify(accountStatusRepository, never()).saveAndFlush(any());
    }

    @Test
    @DisplayName("reactivate should propagate the exception thrown by the reactivation validator")
    void testReactivate_shouldPropagateValidatorFailure() {
        UUID id = UUID.randomUUID();
        var existing = new AccountStatus();
        var record = new AccountReactivationRecord("comment", null);

        when(accountRepository.existsById(id)).thenReturn(true);
        when(accountStatusRepository.findByAccountId(id)).thenReturn(Optional.of(existing));
        doThrow(new ApiException(HttpStatus.BAD_REQUEST.value(),
            I18nMessage.of("error.account.status.nothing_to_reactivate",
                Map.of("id", id.toString()))))
            .when(accountReactivationValidator).validate(eq(existing), eq(record), eq(id));

        ApiException ex = assertThrows(ApiException.class,
            () -> accountService.reactivate(userPrincipal, id, record));

        assertEquals(400, ex.getStatusCode());
        assertEquals("error.account.status.nothing_to_reactivate", ex.getError().key());
        verify(accountStatusRepository, never()).saveAndFlush(any());
    }

    @Test
    @DisplayName("reactivate should close the suspension period, save and return the refreshed view")
    void testReactivate_shouldApplyFieldsSaveAndReturnView() {
        UUID id = UUID.randomUUID();
        var view = new AccountDistinctView();
        view.setId(id);
        var existing = new AccountStatus();
        OffsetDateTime suspensionStart = OffsetDateTime.now().minusDays(1);
        existing.setSuspensionPeriod(commonMapper.toRange(new PeriodRecord(suspensionStart, null)));
        var record = new AccountReactivationRecord("comment", null);

        when(accountRepository.existsById(id)).thenReturn(true);
        when(accountStatusRepository.findByAccountId(id)).thenReturn(Optional.of(existing));
        when(accountStatusRepository.saveAndFlush(existing)).thenReturn(existing);
        when(accountDistinctViewRepository.findFirstById(id)).thenReturn(Optional.of(view));

        AccountDistinctView result = accountService.reactivate(userPrincipal, id, record);

        assertSame(view, result);
        assertEquals(suspensionStart.toInstant(),
            commonMapper.startOf(existing.getSuspensionPeriod()).toInstant());
        assertNotNull(commonMapper.endOf(existing.getSuspensionPeriod()));
        assertEquals("comment", existing.getReactivationComment());
        assertEquals(ADMIN_ID, existing.getUpdatedBy());
        verify(accountReactivationValidator).validate(existing, record, id);
        verify(accountStatusRepository).saveAndFlush(existing);

        var inOrder = inOrder(rlsInterceptor, accountRepository);
        inOrder.verify(rlsInterceptor).securize(userPrincipal);
        inOrder.verify(accountRepository).existsById(id);
    }

    @Test
    @DisplayName("reactivate should push the validity end of a deactivated account and preserve its deactivation fields")
    void testReactivate_shouldPushValidityEndOfDeactivatedAccount() {
        UUID id = UUID.randomUUID();
        var view = new AccountDistinctView();
        view.setId(id);
        var existing = new AccountStatus();
        OffsetDateTime validityStart = OffsetDateTime.now().minusDays(30);
        existing.setValidityPeriod(commonMapper.toRange(
            new PeriodRecord(validityStart, OffsetDateTime.now().minusDays(1))));
        existing.setDeactivationReason("REASON");
        existing.setDeactivationSubreason("SUBREASON");
        existing.setDeactivationComment("deactivation comment");
        OffsetDateTime newEnd = OffsetDateTime.now().plusYears(1);
        var record = new AccountReactivationRecord("comment", newEnd);

        when(accountRepository.existsById(id)).thenReturn(true);
        when(accountStatusRepository.findByAccountId(id)).thenReturn(Optional.of(existing));
        when(accountStatusRepository.saveAndFlush(existing)).thenReturn(existing);
        when(accountDistinctViewRepository.findFirstById(id)).thenReturn(Optional.of(view));

        AccountDistinctView result = accountService.reactivate(userPrincipal, id, record);

        assertSame(view, result);
        assertEquals(validityStart.toInstant(),
            commonMapper.startOf(existing.getValidityPeriod()).toInstant());
        assertEquals(newEnd.toInstant(),
            commonMapper.endOf(existing.getValidityPeriod()).toInstant());
        assertEquals("comment", existing.getReactivationComment());
        assertEquals("REASON", existing.getDeactivationReason());
        assertEquals("SUBREASON", existing.getDeactivationSubreason());
        assertEquals("deactivation comment", existing.getDeactivationComment());
        assertEquals(ADMIN_ID, existing.getUpdatedBy());
        verify(accountReactivationValidator).validate(existing, record, id);
        verify(accountStatusRepository).saveAndFlush(existing);
    }

    @Test
    @DisplayName("updateValidity should throw 404 when account not found")
    void testUpdateValidity_shouldThrow404WhenAccountNotFound() {
        UUID id = UUID.randomUUID();
        var record = new AccountValidityRecord(OffsetDateTime.now().plusDays(10));

        when(accountRepository.existsById(id)).thenReturn(false);

        ApiException ex = assertThrows(ApiException.class,
            () -> accountService.updateValidity(userPrincipal, id, record));

        assertEquals(404, ex.getStatusCode());
        assertEquals("error.account.not_found", ex.getError().key());
        verify(accountValidityValidator, never()).validate(any(), any(), any());
        verify(accountStatusRepository, never()).saveAndFlush(any());
    }

    @Test
    @DisplayName("updateValidity should throw 404 when account status row does not exist")
    void testUpdateValidity_shouldThrow404WhenStatusNotFound() {
        UUID id = UUID.randomUUID();
        var record = new AccountValidityRecord(OffsetDateTime.now().plusDays(10));

        when(accountRepository.existsById(id)).thenReturn(true);
        when(accountStatusRepository.findByAccountId(id)).thenReturn(Optional.empty());

        ApiException ex = assertThrows(ApiException.class,
            () -> accountService.updateValidity(userPrincipal, id, record));

        assertEquals(404, ex.getStatusCode());
        assertEquals("error.account.status.not_found", ex.getError().key());
        verify(accountValidityValidator, never()).validate(any(), any(), any());
        verify(accountStatusRepository, never()).saveAndFlush(any());
    }

    @Test
    @DisplayName("updateValidity should set the validity start, preserve the end, save and return the refreshed view")
    void testUpdateValidity_shouldApplyFieldsSaveAndReturnView() {
        UUID id = UUID.randomUUID();
        var view = new AccountDistinctView();
        view.setId(id);
        var existing = new AccountStatus();
        OffsetDateTime existingEnd = START.plusYears(2);
        existing.setValidityPeriod(commonMapper.toRange(new PeriodRecord(START, existingEnd)));
        OffsetDateTime newStart = START.plusDays(10);
        var record = new AccountValidityRecord(newStart);

        when(accountRepository.existsById(id)).thenReturn(true);
        when(accountStatusRepository.findByAccountId(id)).thenReturn(Optional.of(existing));
        when(accountStatusRepository.saveAndFlush(existing)).thenReturn(existing);
        when(accountDistinctViewRepository.findFirstById(id)).thenReturn(Optional.of(view));

        AccountDistinctView result = accountService.updateValidity(userPrincipal, id, record);

        assertSame(view, result);
        assertEquals(newStart, commonMapper.startOf(existing.getValidityPeriod()));
        assertEquals(existingEnd, commonMapper.endOf(existing.getValidityPeriod()));
        assertEquals(ADMIN_ID, existing.getUpdatedBy());
        verify(accountValidityValidator).validate(existing, record, id);
        verify(accountStatusRepository).saveAndFlush(existing);

        var inOrder = inOrder(rlsInterceptor, accountRepository);
        inOrder.verify(rlsInterceptor).securize(userPrincipal);
        inOrder.verify(accountRepository).existsById(id);
    }

    @Test
    @DisplayName("updateValidity should propagate the exception thrown by the validity validator")
    void testUpdateValidity_shouldPropagateValidatorFailure() {
        UUID id = UUID.randomUUID();
        var existing = new AccountStatus();
        var record = new AccountValidityRecord(OffsetDateTime.now().plusDays(10));

        when(accountRepository.existsById(id)).thenReturn(true);
        when(accountStatusRepository.findByAccountId(id)).thenReturn(Optional.of(existing));
        doThrow(new ApiException(HttpStatus.BAD_REQUEST.value(),
            I18nMessage.of("error.account.status.validity_start_not_in_future",
                Map.of("id", id.toString()))))
            .when(accountValidityValidator).validate(eq(existing), eq(record), eq(id));

        ApiException ex = assertThrows(ApiException.class,
            () -> accountService.updateValidity(userPrincipal, id, record));

        assertEquals(400, ex.getStatusCode());
        assertEquals("error.account.status.validity_start_not_in_future", ex.getError().key());
        verify(accountStatusRepository, never()).saveAndFlush(any());
    }

    @Test
    @DisplayName("updateActivation should throw 404 when no status row exists, without invoking the validator")
    void testUpdateActivation_shouldThrow404WhenNoStatus() {
        UUID id = UUID.randomUUID();

        when(accountRepository.existsById(id)).thenReturn(true);
        when(accountStatusRepository.findByAccountId(id)).thenReturn(Optional.empty());

        ApiException ex = assertThrows(ApiException.class,
            () -> accountService.updateActivation(userPrincipal, id,
                new AccountActivationRecord(OffsetDateTime.now())));

        assertEquals(404, ex.getStatusCode());
        assertEquals("error.account.status.not_found", ex.getError().key());
        verify(accountActivationValidator, never()).validate(any(), any(), any());
    }

    @Test
    @DisplayName("updateActivation should propagate the exception thrown by the validator")
    void testUpdateActivation_shouldPropagateValidatorFailure() {
        UUID id = UUID.randomUUID();
        var existing = new AccountStatus();

        when(accountRepository.existsById(id)).thenReturn(true);
        when(accountStatusRepository.findByAccountId(id)).thenReturn(Optional.of(existing));
        doThrow(new ApiException(HttpStatus.BAD_REQUEST.value(),
            I18nMessage.of("error.account.status.activation.already_activated",
                Map.of("id", id.toString()))))
            .when(accountActivationValidator).validate(eq(existing), any(), eq(id));

        ApiException ex = assertThrows(ApiException.class,
            () -> accountService.updateActivation(userPrincipal, id,
                new AccountActivationRecord(OffsetDateTime.now())));

        assertEquals(400, ex.getStatusCode());
        assertEquals("error.account.status.activation.already_activated", ex.getError().key());
        verify(accountStatusRepository, never()).saveAndFlush(any());
    }

    @Test
    @DisplayName("updateActivation should set activationAt and save on happy path")
    void testUpdateActivation_shouldSucceedOnHappyPath() {
        UUID id = UUID.randomUUID();
        var view = new AccountDistinctView();
        view.setId(id);
        var existing = new AccountStatus();
        OffsetDateTime activationAt = OffsetDateTime.now().minusHours(1);

        when(accountRepository.existsById(id)).thenReturn(true);
        when(accountDistinctViewRepository.findFirstById(id)).thenReturn(Optional.of(view));
        when(accountStatusRepository.findByAccountId(id)).thenReturn(Optional.of(existing));
        when(accountStatusRepository.saveAndFlush(existing)).thenReturn(existing);

        AccountDistinctView result = accountService.updateActivation(userPrincipal, id,
            new AccountActivationRecord(activationAt));

        assertNotNull(result);
        assertEquals(activationAt, existing.getActivationAt());
        assertEquals(ADMIN_ID, existing.getUpdatedBy());
        verify(accountActivationValidator).validate(eq(existing), any(), eq(id));
        verify(accountStatusRepository).saveAndFlush(existing);

        var inOrder = inOrder(rlsInterceptor, accountRepository);
        inOrder.verify(rlsInterceptor).securize(userPrincipal);
        inOrder.verify(accountRepository).existsById(id);
    }

    @Test
    @DisplayName("updateActivation should throw 404 when account not found")
    void testUpdateActivation_shouldThrow404WhenAccountNotFound() {
        UUID id = UUID.randomUUID();
        when(accountRepository.existsById(id)).thenReturn(false);

        ApiException ex = assertThrows(ApiException.class,
            () -> accountService.updateActivation(userPrincipal, id,
                new AccountActivationRecord(OffsetDateTime.now())));

        assertEquals(404, ex.getStatusCode());
        assertEquals("error.account.not_found", ex.getError().key());
        verify(accountActivationValidator, never()).validate(any(), any(), any());
    }
}
