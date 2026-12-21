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

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertSame;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.inOrder;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import io.github.linagora.linid.im.api.model.account.AccountActivationRecord;
import io.github.linagora.linid.im.api.model.account.AccountApplicationRightMapper;
import io.github.linagora.linid.im.api.model.account.AccountDTO;
import io.github.linagora.linid.im.api.model.account.AccountDeactivationRecord;
import io.github.linagora.linid.im.api.model.account.AccountGroupMapper;
import io.github.linagora.linid.im.api.model.account.AccountGroupViewDTO;
import io.github.linagora.linid.im.api.model.account.AccountMapper;
import io.github.linagora.linid.im.api.model.account.AccountOrganizationalUnitMapper;
import io.github.linagora.linid.im.api.model.account.AccountOrganizationalUnitViewDTO;
import io.github.linagora.linid.im.api.model.account.AccountReactivationRecord;
import io.github.linagora.linid.im.api.model.account.AccountRecord;
import io.github.linagora.linid.im.api.model.account.AccountSearchResultDTO;
import io.github.linagora.linid.im.api.model.account.AccountSuspensionRecord;
import io.github.linagora.linid.im.api.model.account.AccountUpdateRecord;
import io.github.linagora.linid.im.api.model.account.AccountValidityRecord;
import io.github.linagora.linid.im.api.model.account.AccountViewDTO;
import io.github.linagora.linid.im.api.model.common.AvatarEntity;
import io.github.linagora.linid.im.api.model.common.PeriodRecord;
import io.github.linagora.linid.im.api.model.sync.RecomputeRightsDTO;
import io.github.linagora.linid.im.api.model.sync.RecomputeStatusDTO;
import io.github.linagora.linid.im.api.model.user.UserPrincipal;
import io.github.linagora.linid.im.api.persistence.model.Account;
import io.github.linagora.linid.im.api.persistence.model.AccountApplicationRightViewQueryFilterDto;
import io.github.linagora.linid.im.api.persistence.model.AccountDistinctView;
import io.github.linagora.linid.im.api.persistence.model.AccountGroupView;
import io.github.linagora.linid.im.api.persistence.model.AccountGroupViewQueryFilterDto;
import io.github.linagora.linid.im.api.persistence.model.AccountOrganizationalUnitView;
import io.github.linagora.linid.im.api.persistence.model.AccountOrganizationalUnitViewQueryFilterDto;
import io.github.linagora.linid.im.api.persistence.model.AccountSearchResultProjection;
import io.github.linagora.linid.im.api.persistence.model.AccountViewQueryFilterDto;
import io.github.linagora.linid.im.api.service.AccountService;
import io.github.linagora.linid.im.api.service.AvatarService;
import io.github.linagora.linid.im.api.service.ComputedRightService;
import io.github.linagora.linid.im.api.service.OrganizationalUnitService;
import io.github.linagora.linid.im.api.service.SyncApiService;
import io.github.linagora.linid.im.corelib.exception.ApiException;
import io.github.linagora.linid.im.corelib.i18n.I18nMessage;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageImpl;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;

@ExtendWith(MockitoExtension.class)
@DisplayName("Test class: AccountController")
class AccountControllerTest {

    @Mock
    private AvatarService avatarService;

    @Mock
    private AccountService accountService;

    @Mock
    private AccountMapper accountMapper;

    @Mock
    private PagedResponseStatusResolver pagedResponseStatusResolver;

    @Mock
    private OrganizationalUnitService organizationalUnitService;

    @Mock
    private AccountOrganizationalUnitMapper accountOrganizationalUnitMapper;

    @Mock
    private AccountGroupMapper accountGroupMapper;

    @Mock
    private SyncApiService syncApiService;

    @Mock
    private ComputedRightService computedRightService;

    @Mock
    private AccountApplicationRightMapper accountApplicationRightMapper;

    @InjectMocks
    private AccountController accountController;

    private UserPrincipal userPrincipal;

    private static final UUID ADMIN_ID = UUID.fromString("00000000-0000-0000-0000-000000000001");

    private static final String ADMIN_FULL_NAME = "Admin User";

    private static final OffsetDateTime START = OffsetDateTime.parse("2100-01-01T00:00:00Z");

    @BeforeEach
    void setUp() {
        userPrincipal = new UserPrincipal();
        userPrincipal.setId(ADMIN_ID);
        userPrincipal.setEmail("admin@example.com");
    }

    private Account createSampleEntity() {
        Account entity = new Account();
        entity.setId(UUID.randomUUID());
        entity.setExternalId("ext-001");
        entity.setLastname("Doe");
        entity.setFirstname("John");
        entity.setEmail("john@example.com");
        entity.setCreatedBy(ADMIN_ID);
        entity.setUpdatedBy(ADMIN_ID);
        entity.setInsertDate(OffsetDateTime.now());
        entity.setUpdateDate(OffsetDateTime.now());
        return entity;
    }

    private AccountDTO createSampleDTO(final Account entity) {
        return AccountDTO.builder()
            .id(entity.getId())
            .externalId(entity.getExternalId())
            .lastname(entity.getLastname())
            .firstname(entity.getFirstname())
            .email(entity.getEmail())
            .createdBy(entity.getCreatedBy())
            .updatedBy(entity.getUpdatedBy())
            .insertDate(entity.getInsertDate())
            .updateDate(entity.getUpdateDate())
            .build();
    }

    private AccountDistinctView createSampleViewEntity() {
        Account entity = new Account();
        return AccountDistinctView.builder()
            .id(entity.getId())
            .externalId(entity.getExternalId())
            .lastname(entity.getLastname())
            .firstname(entity.getFirstname())
            .email(entity.getEmail())
            .createdBy(ADMIN_FULL_NAME)
            .updatedBy(ADMIN_FULL_NAME)
            .insertDate(entity.getInsertDate())
            .updateDate(entity.getUpdateDate())
            .build();
    }

    private AccountViewDTO createSampleViewDTO(final AccountDistinctView viewEntity) {
        return AccountViewDTO.builder()
            .id(viewEntity.getId())
            .externalId(viewEntity.getExternalId())
            .lastname(viewEntity.getLastname())
            .firstname(viewEntity.getFirstname())
            .email(viewEntity.getEmail())
            .createdBy(viewEntity.getCreatedBy())
            .updatedBy(viewEntity.getUpdatedBy())
            .insertDate(viewEntity.getInsertDate())
            .updateDate(viewEntity.getUpdateDate())
            .build();
    }

    @Test
    @DisplayName("Should create account and return 201")
    void testCreate_shouldReturn201WithAccountDTO() {
        UUID ouId = UUID.randomUUID();
        var request = new AccountRecord("ext-001", "Doe", "John", "john@example.com", new PeriodRecord(START, null), ouId, UUID.randomUUID(), Map.of());
        var entity = createSampleEntity();
        var dto = createSampleDTO(entity);
        when(accountService.create(userPrincipal, request)).thenReturn(entity);
        when(accountMapper.toDTO(entity)).thenReturn(dto);

        ResponseEntity<AccountDTO> response = accountController.create(userPrincipal, request);

        assertEquals(HttpStatus.CREATED, response.getStatusCode());
        assertNotNull(response.getBody());
        assertEquals(entity.getId(), response.getBody().getId());
        assertEquals("ext-001", response.getBody().getExternalId());
        assertEquals("Doe", response.getBody().getLastname());
        assertEquals("John", response.getBody().getFirstname());
        assertEquals("john@example.com", response.getBody().getEmail());
        assertEquals(ADMIN_ID, response.getBody().getCreatedBy());
        assertEquals(ADMIN_ID, response.getBody().getUpdatedBy());
        assertNotNull(response.getBody().getInsertDate());
        assertNotNull(response.getBody().getUpdateDate());
        var inOrder = inOrder(organizationalUnitService, accountService);
        inOrder.verify(organizationalUnitService).existsById(userPrincipal, ouId);
        inOrder.verify(accountService).create(userPrincipal, request);
    }

    @Test
    @DisplayName("Should create an account without organizational unit, without checking any organizational unit")
    void testCreate_shouldNotCheckOrganizationalUnitWhenAbsent() {
        var request = new AccountRecord("ext-001", "Doe", "John", "john@example.com", new PeriodRecord(START, null),
            null, null, Map.of());
        var entity = createSampleEntity();
        when(accountService.create(userPrincipal, request)).thenReturn(entity);
        when(accountMapper.toDTO(entity)).thenReturn(createSampleDTO(entity));

        ResponseEntity<AccountDTO> response = accountController.create(userPrincipal, request);

        assertEquals(HttpStatus.CREATED, response.getStatusCode());
        verify(organizationalUnitService, never()).existsById(any(), any());
        verify(accountService).create(userPrincipal, request);
    }

    @Test
    @DisplayName("Should return paginated accounts with mapped DTOs")
    @SuppressWarnings("unchecked")
    void testFindAll_shouldReturnPaginatedAccountDTOs() {
        var entity = createSampleViewEntity();
        var pageable = PageRequest.of(0, 10);
        var filters = new AccountViewQueryFilterDto();
        when(
            accountService.findAll(any(UserPrincipal.class), any(AccountViewQueryFilterDto.class), any(Pageable.class)))
            .thenReturn(new PageImpl<>(List.of(entity)));
        when(accountMapper.toDTO(entity)).thenReturn(createSampleViewDTO(entity));
        when(pagedResponseStatusResolver.resolve(any(Page.class)))
            .thenAnswer(invocation -> ResponseEntity.ok(invocation.getArgument(0)));

        ResponseEntity<Page<AccountViewDTO>> response =
            accountController.findAll(userPrincipal, filters, pageable);

        assertEquals(HttpStatus.OK, response.getStatusCode());
        assertNotNull(response.getBody());
        assertEquals(1, response.getBody().getTotalElements());
    }

    @Test
    @DisplayName("Should return the paginated organizational units of the account")
    void testFindAllOrganizationalUnits_shouldReturnPaginatedDTOs() {
        var accountId = UUID.randomUUID();
        var entity = AccountOrganizationalUnitView.builder()
            .id(UUID.randomUUID())
            .accountId(accountId)
            .name("Headquarters")
            .type("DIVISION")
            .build();
        var dto = AccountOrganizationalUnitViewDTO.builder()
            .id(entity.getId())
            .name(entity.getName())
            .type(entity.getType())
            .build();
        var filters = new AccountOrganizationalUnitViewQueryFilterDto();
        when(accountService.findAllOrganizationalUnits(
            any(UserPrincipal.class),
            any(AccountOrganizationalUnitViewQueryFilterDto.class),
            any(Pageable.class)))
            .thenReturn(new PageImpl<>(List.of(entity)));
        when(accountOrganizationalUnitMapper.toDTO(entity)).thenReturn(dto);
        when(pagedResponseStatusResolver.resolve(any(Page.class)))
            .thenAnswer(invocation -> ResponseEntity.ok(invocation.getArgument(0)));

        ResponseEntity<Page<AccountOrganizationalUnitViewDTO>> response =
            accountController.findAllOrganizationalUnits(userPrincipal, accountId, filters, PageRequest.of(0, 10));

        assertEquals(HttpStatus.OK, response.getStatusCode());
        assertNotNull(response.getBody());
        assertEquals(1, response.getBody().getTotalElements());
        assertEquals(entity.getId(), response.getBody().getContent().getFirst().getId());
    }

    @Test
    @DisplayName("Should restrict the organizational units listing to the requested account")
    void testFindAllOrganizationalUnits_shouldFilterOnAccountId() {
        var accountId = UUID.randomUUID();
        var filters = new AccountOrganizationalUnitViewQueryFilterDto();
        when(accountService.findAllOrganizationalUnits(any(), any(), any()))
            .thenReturn(new PageImpl<>(List.of()));
        when(pagedResponseStatusResolver.resolve(any(Page.class)))
            .thenAnswer(invocation -> ResponseEntity.ok(invocation.getArgument(0)));

        accountController.findAllOrganizationalUnits(userPrincipal, accountId, filters, Pageable.unpaged());

        assertEquals(List.of(accountId.toString()), filters.getAccountId());
        verify(accountService).existsById(userPrincipal, accountId);
    }

    @Test
    @DisplayName("Should propagate the 404 raised when the account does not exist")
    void testFindAllOrganizationalUnits_shouldPropagateUnknownAccount() {
        var accountId = UUID.randomUUID();
        var filters = new AccountOrganizationalUnitViewQueryFilterDto();
        doThrow(new ApiException(404, I18nMessage.of("error.account.not_found")))
            .when(accountService).existsById(userPrincipal, accountId);

        var exception = assertThrows(ApiException.class, () -> accountController.findAllOrganizationalUnits(
            userPrincipal, accountId, filters, Pageable.unpaged()));

        assertEquals(404, exception.getStatusCode());
        verify(accountService, never()).findAllOrganizationalUnits(any(), any(), any());
    }

    @Test
    @DisplayName("Should return the paginated groups of the account")
    void testFindAllGroups_shouldReturnPaginatedDTOs() {
        var accountId = UUID.randomUUID();
        var entity = AccountGroupView.builder()
            .id(UUID.randomUUID())
            .accountId(accountId)
            .code("developers")
            .name("Developers")
            .build();
        var dto = AccountGroupViewDTO.builder()
            .id(entity.getId())
            .code(entity.getCode())
            .name(entity.getName())
            .build();
        var filters = new AccountGroupViewQueryFilterDto();
        when(accountService.findAllGroups(
            any(UserPrincipal.class),
            any(AccountGroupViewQueryFilterDto.class),
            any(Pageable.class)))
            .thenReturn(new PageImpl<>(List.of(entity)));
        when(accountGroupMapper.toDTO(entity)).thenReturn(dto);
        when(pagedResponseStatusResolver.resolve(any(Page.class)))
            .thenAnswer(invocation -> ResponseEntity.ok(invocation.getArgument(0)));

        ResponseEntity<Page<AccountGroupViewDTO>> response =
            accountController.findAllGroups(userPrincipal, accountId, filters, PageRequest.of(0, 10));

        assertEquals(HttpStatus.OK, response.getStatusCode());
        assertNotNull(response.getBody());
        assertEquals(1, response.getBody().getTotalElements());
        assertEquals(entity.getId(), response.getBody().getContent().getFirst().getId());
    }

    @Test
    @DisplayName("Should restrict the groups listing to the requested account")
    void testFindAllGroups_shouldFilterOnAccountId() {
        var accountId = UUID.randomUUID();
        var filters = new AccountGroupViewQueryFilterDto();
        when(accountService.findAllGroups(any(), any(), any()))
            .thenReturn(new PageImpl<>(List.of()));
        when(pagedResponseStatusResolver.resolve(any(Page.class)))
            .thenAnswer(invocation -> ResponseEntity.ok(invocation.getArgument(0)));

        accountController.findAllGroups(userPrincipal, accountId, filters, Pageable.unpaged());

        assertEquals(List.of(accountId.toString()), filters.getAccountId());
        verify(accountService).existsById(userPrincipal, accountId);
    }

    @Test
    @DisplayName("Should propagate the 404 raised when the account of the groups listing does not exist")
    void testFindAllGroups_shouldPropagateUnknownAccount() {
        var accountId = UUID.randomUUID();
        var filters = new AccountGroupViewQueryFilterDto();
        doThrow(new ApiException(404, I18nMessage.of("error.account.not_found")))
            .when(accountService).existsById(userPrincipal, accountId);

        var exception = assertThrows(ApiException.class, () -> accountController.findAllGroups(
            userPrincipal, accountId, filters, Pageable.unpaged()));

        assertEquals(404, exception.getStatusCode());
        verify(accountService, never()).findAllGroups(any(), any(), any());
    }

    @Test
    @DisplayName("Should return account by ID with 200")
    void testFindById_shouldReturn200WithAccount() {
        var entity = createSampleViewEntity();
        var dto = createSampleViewDTO(entity);
        when(accountService.findById(userPrincipal, entity.getId())).thenReturn(entity);
        when(accountMapper.toDTO(entity)).thenReturn(dto);

        ResponseEntity<AccountViewDTO> response = accountController.findById(userPrincipal, entity.getId());

        assertEquals(HttpStatus.OK, response.getStatusCode());
        assertNotNull(response.getBody());
        assertEquals(entity.getId(), response.getBody().getId());
    }

    @Test
    @DisplayName("Should search accounts and return the page of their identity only, with the status of the page")
    void testSearch_shouldReturnThePageOfAccountSearchResultDTOs() {
        var pageable = PageRequest.of(0, 10);
        var result = mock(AccountSearchResultProjection.class);
        var dto = AccountSearchResultDTO.builder().id(UUID.randomUUID()).lastname("Doe").build();
        when(accountService.search(userPrincipal, "doe", pageable)).thenReturn(new PageImpl<>(List.of(result)));
        when(accountMapper.toDTO(result)).thenReturn(dto);
        when(pagedResponseStatusResolver.resolve(any(Page.class)))
            .thenAnswer(invocation -> ResponseEntity.status(HttpStatus.PARTIAL_CONTENT)
                .body(invocation.getArgument(0)));

        ResponseEntity<Page<AccountSearchResultDTO>> response = accountController.search(userPrincipal, "doe",
            pageable);

        assertEquals(HttpStatus.PARTIAL_CONTENT, response.getStatusCode());
        assertNotNull(response.getBody());
        assertEquals(List.of(dto), response.getBody().getContent());
    }

    @Test
    @DisplayName("Should update account and return 200 with AccountViewDTO")
    void testUpdate_shouldReturn200WithAccountViewDTO() {
        UUID id = UUID.randomUUID();
        var record = new AccountUpdateRecord("Smith", "Jane", "jane@example.com", null);
        var entity = createSampleViewEntity();
        var dto = createSampleViewDTO(entity);
        when(accountService.update(userPrincipal, id, record)).thenReturn(entity);
        when(accountMapper.toDTO(entity)).thenReturn(dto);

        ResponseEntity<AccountViewDTO> response = accountController.update(userPrincipal, id, record);

        assertEquals(HttpStatus.OK, response.getStatusCode());
        assertNotNull(response.getBody());
        assertEquals(entity.getId(), response.getBody().getId());
        verify(accountService).update(userPrincipal, id, record);
    }

    @Test
    @DisplayName("Should delete account and return 204")
    void testDeleteById_shouldReturn204() {
        UUID id = UUID.randomUUID();

        ResponseEntity<Void> response = accountController.deleteById(userPrincipal, id);

        assertEquals(HttpStatus.NO_CONTENT, response.getStatusCode());
        verify(accountService).deleteById(userPrincipal, id);
        verify(avatarService).deleteQuietly(AvatarEntity.ACCOUNTS, id);
    }

    @Test
    @DisplayName("recomputeRights should check that the caller can change the account, then answer 202 with the answer of "
        + "sync-api")
    void testRecomputeRights_shouldReturn202WithTheAnswerOfSyncApi() {
        UUID id = UUID.randomUUID();
        var answer = new RecomputeRightsDTO(true);
        when(syncApiService.recomputeAccountRights(id)).thenReturn(answer);

        ResponseEntity<RecomputeRightsDTO> response = accountController.recomputeRights(userPrincipal, id);

        assertEquals(HttpStatus.ACCEPTED, response.getStatusCode());
        assertEquals(answer, response.getBody());
        var order = inOrder(accountService, syncApiService);
        order.verify(accountService).ensureChangeable(userPrincipal, id);
        order.verify(syncApiService).recomputeAccountRights(id);
    }

    @Test
    @DisplayName("recomputeRights should propagate the 404 of an unknown account without calling sync-api")
    void testRecomputeRights_shouldPropagateUnknownAccount() {
        UUID id = UUID.randomUUID();
        doThrow(new ApiException(404, I18nMessage.of("error.account.not_found")))
            .when(accountService).ensureChangeable(userPrincipal, id);

        var exception = assertThrows(ApiException.class, () -> accountController.recomputeRights(userPrincipal, id));

        assertEquals(404, exception.getStatusCode());
        verify(syncApiService, never()).recomputeAccountRights(any());
    }

    @Test
    @DisplayName("recomputeRights should propagate the 403 of an account the caller cannot change without calling "
        + "sync-api")
    void testRecomputeRights_shouldPropagateAccountNotChangeable() {
        UUID id = UUID.randomUUID();
        doThrow(new ApiException(403, I18nMessage.of("error.access.denied")))
            .when(accountService).ensureChangeable(userPrincipal, id);

        var exception = assertThrows(ApiException.class, () -> accountController.recomputeRights(userPrincipal, id));

        assertEquals(403, exception.getStatusCode());
        verify(syncApiService, never()).recomputeAccountRights(any());
    }

    @Test
    @DisplayName("Should suspend account and return 200 with AccountViewDTO")
    void testSuspend_shouldReturn200WithAccountViewDTO() {
        UUID id = UUID.randomUUID();
        var record = new AccountSuspensionRecord(new PeriodRecord(START, null), "REASON", null, null);
        var entity = createSampleViewEntity();
        var dto = createSampleViewDTO(entity);
        when(accountService.suspend(userPrincipal, id, record)).thenReturn(entity);
        when(accountMapper.toDTO(entity)).thenReturn(dto);

        ResponseEntity<AccountViewDTO> response = accountController.suspend(userPrincipal, id, record);

        assertEquals(HttpStatus.OK, response.getStatusCode());
        assertNotNull(response.getBody());
        assertEquals(entity.getId(), response.getBody().getId());
        verify(accountService).suspend(userPrincipal, id, record);
    }

    @Test
    @DisplayName("Should deactivate account and return 200 with AccountViewDTO")
    void testDeactivate_shouldReturn200WithAccountViewDTO() {
        UUID id = UUID.randomUUID();
        var record = new AccountDeactivationRecord(START, "REASON", null, null);
        var entity = createSampleViewEntity();
        var dto = createSampleViewDTO(entity);
        when(accountService.deactivate(userPrincipal, id, record)).thenReturn(entity);
        when(accountMapper.toDTO(entity)).thenReturn(dto);

        ResponseEntity<AccountViewDTO> response = accountController.deactivate(userPrincipal, id, record);

        assertEquals(HttpStatus.OK, response.getStatusCode());
        assertNotNull(response.getBody());
        assertEquals(entity.getId(), response.getBody().getId());
        verify(accountService).deactivate(userPrincipal, id, record);
    }

    @Test
    @DisplayName("Should reactivate account and return 200 with AccountViewDTO")
    void testReactivate_shouldReturn200WithAccountViewDTO() {
        UUID id = UUID.randomUUID();
        var record = new AccountReactivationRecord("Investigation closed", null);
        var entity = createSampleViewEntity();
        var dto = createSampleViewDTO(entity);
        when(accountService.reactivate(userPrincipal, id, record)).thenReturn(entity);
        when(accountMapper.toDTO(entity)).thenReturn(dto);

        ResponseEntity<AccountViewDTO> response = accountController.reactivate(userPrincipal, id, record);

        assertEquals(HttpStatus.OK, response.getStatusCode());
        assertNotNull(response.getBody());
        assertEquals(entity.getId(), response.getBody().getId());
        verify(accountService).reactivate(userPrincipal, id, record);
    }

    @Test
    @DisplayName("Should activate account and return 200 with AccountViewDTO")
    void testActivate_shouldReturn200WithAccountViewDTO() {
        UUID id = UUID.randomUUID();
        var record = new AccountActivationRecord(OffsetDateTime.now());
        var entity = createSampleViewEntity();
        var dto = createSampleViewDTO(entity);
        when(accountService.updateActivation(userPrincipal, id, record)).thenReturn(entity);
        when(accountMapper.toDTO(entity)).thenReturn(dto);

        ResponseEntity<AccountViewDTO> response = accountController.activate(userPrincipal, id, record);

        assertEquals(HttpStatus.OK, response.getStatusCode());
        assertNotNull(response.getBody());
        assertEquals(entity.getId(), response.getBody().getId());
    }

    @Test
    @DisplayName("Should schedule activation and return 200 with AccountViewDTO")
    void testScheduleActivation_shouldReturn200WithAccountViewDTO() {
        UUID id = UUID.randomUUID();
        var record = new AccountValidityRecord(START);
        var entity = createSampleViewEntity();
        var dto = createSampleViewDTO(entity);
        when(accountService.updateValidity(userPrincipal, id, record)).thenReturn(entity);
        when(accountMapper.toDTO(entity)).thenReturn(dto);

        ResponseEntity<AccountViewDTO> response = accountController.scheduleActivation(userPrincipal, id, record);

        assertEquals(HttpStatus.OK, response.getStatusCode());
        assertNotNull(response.getBody());
        assertEquals(entity.getId(), response.getBody().getId());
        verify(accountService).updateValidity(userPrincipal, id, record);
    }

    @Test
    @DisplayName("Should return the computed rights of the account with the status resolved from the page")
    void testFindAllApplications() {
        var accountId = UUID.randomUUID();
        var filters = new AccountApplicationRightViewQueryFilterDto();
        var resolved = ResponseEntity.ok(new PageImpl<>(List.<Object>of()));
        when(computedRightService.findAllByAccountId(userPrincipal, accountId, filters, Pageable.unpaged()))
            .thenReturn(new PageImpl<>(List.of()));
        when(pagedResponseStatusResolver.resolve(any())).thenAnswer(invocation -> resolved);

        var response = accountController.findAllApplications(userPrincipal, accountId, filters, Pageable.unpaged());

        assertSame(resolved, response);
    }

    @Test
    @DisplayName("getRecomputeStatus should return the status of the recomputation answered by sync-api")
    void testGetRecomputeStatus_shouldReturnTheStatusOfSyncApi() {
        UUID id = UUID.randomUUID();
        var status = new RecomputeStatusDTO(true);
        when(syncApiService.getAccountRecomputeStatus(id)).thenReturn(status);

        ResponseEntity<RecomputeStatusDTO> response = accountController.getRecomputeStatus(userPrincipal, id);

        assertEquals(HttpStatus.OK, response.getStatusCode());
        assertEquals(status, response.getBody());
        var order = inOrder(accountService, syncApiService);
        order.verify(accountService).existsById(userPrincipal, id);
        order.verify(syncApiService).getAccountRecomputeStatus(id);
    }

    @Test
    @DisplayName("getRecomputeStatus should propagate the 404 of an unknown account without calling sync-api")
    void testGetRecomputeStatus_shouldPropagateUnknownAccount() {
        UUID id = UUID.randomUUID();
        doThrow(new ApiException(404, I18nMessage.of("error.account.not_found")))
            .when(accountService).existsById(userPrincipal, id);

        assertThrows(ApiException.class, () -> accountController.getRecomputeStatus(userPrincipal, id));

        verify(syncApiService, never()).getAccountRecomputeStatus(any());
    }
}
