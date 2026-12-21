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
import io.github.linagora.linid.im.api.persistence.model.AccountApplicationRightView;
import io.github.linagora.linid.im.api.persistence.model.AccountApplicationRightViewQueryFilterDto;
import io.github.linagora.linid.im.api.persistence.model.ApplicationAccountRightView;
import io.github.linagora.linid.im.api.persistence.model.ApplicationAccountRightViewQueryFilterDto;
import io.github.linagora.linid.im.api.persistence.repository.AccountApplicationRightViewRepository;
import io.github.linagora.linid.im.api.persistence.repository.ApplicationAccountRightViewRepository;
import io.github.linagora.linid.im.corelib.exception.ApiException;
import io.github.linagora.linid.im.corelib.i18n.I18nMessage;
import io.github.zorin95670.specification.SpringQueryFilterSpecification;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.ArgumentMatchers;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.data.domain.PageImpl;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.data.jpa.domain.Specification;
import org.springframework.http.HttpStatus;

import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertInstanceOf;
import static org.junit.jupiter.api.Assertions.assertSame;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.inOrder;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
@DisplayName("Test class: ComputedRightServiceImpl")
class ComputedRightServiceImplTest {

    @Mock
    private AccountApplicationRightViewRepository accountApplicationRightViewRepository;

    @Mock
    private ApplicationAccountRightViewRepository applicationAccountRightViewRepository;

    @Mock
    private AccountService accountService;

    @Mock
    private ApplicationService applicationService;

    @Mock
    private RlsInterceptor rlsInterceptor;

    @InjectMocks
    private ComputedRightServiceImpl service;

    private UserPrincipal userPrincipal;

    @BeforeEach
    void setUp() {
        userPrincipal = new UserPrincipal();
        userPrincipal.setId(UUID.randomUUID());
        userPrincipal.setEmail("admin@example.com");
    }

    @Test
    @DisplayName("findAllByAccountId should restrict the computed rights to the account")
    void testFindAllByAccountId_shouldRestrictToAccount() {
        var accountId = UUID.randomUUID();
        var filters = new AccountApplicationRightViewQueryFilterDto();
        var entity = AccountApplicationRightView.builder().id(UUID.randomUUID()).accountId(accountId).build();
        when(accountApplicationRightViewRepository.readsAccountRights(accountId)).thenReturn(true);
        when(accountApplicationRightViewRepository.findAll(
            ArgumentMatchers.<Specification<AccountApplicationRightView>>any(),
            ArgumentMatchers.any(Pageable.class)))
            .thenReturn(new PageImpl<>(List.of(entity)));

        var result = service.findAllByAccountId(userPrincipal, accountId, filters, Pageable.unpaged());

        assertEquals(List.of(entity), result.getContent());
        assertEquals(List.of(accountId.toString()), filters.getAccountId());

        var inOrder = inOrder(rlsInterceptor, accountService, accountApplicationRightViewRepository);
        inOrder.verify(rlsInterceptor).securize(userPrincipal);
        inOrder.verify(accountService).existsById(userPrincipal, accountId);
        inOrder.verify(accountApplicationRightViewRepository).readsAccountRights(accountId);
        inOrder.verify(accountApplicationRightViewRepository).findAll(
            ArgumentMatchers.<Specification<AccountApplicationRightView>>any(), ArgumentMatchers.any(Pageable.class));
    }

    @Test
    @DisplayName("findAllByAccountId should sort the applications of the same value by name, then identifier")
    void testFindAllByAccountId_shouldAppendTheTieBreakSort() {
        var accountId = UUID.randomUUID();
        when(accountApplicationRightViewRepository.readsAccountRights(accountId)).thenReturn(true);

        service.findAllByAccountId(userPrincipal, accountId, new AccountApplicationRightViewQueryFilterDto(),
            PageRequest.of(1, 10, Sort.by("computedAt")));

        verify(accountApplicationRightViewRepository).findAll(
            ArgumentMatchers.<Specification<AccountApplicationRightView>>any(),
            ArgumentMatchers.eq(PageRequest.of(1, 10, Sort.by("computedAt", "name", "id"))));
    }

    @Test
    @DisplayName("findAllByAccountId should sort an unpaged request by name, then identifier")
    void testFindAllByAccountId_shouldAppendTheTieBreakSortWhenUnpaged() {
        var accountId = UUID.randomUUID();
        when(accountApplicationRightViewRepository.readsAccountRights(accountId)).thenReturn(true);

        service.findAllByAccountId(userPrincipal, accountId, new AccountApplicationRightViewQueryFilterDto(),
            Pageable.unpaged());

        verify(accountApplicationRightViewRepository).findAll(
            ArgumentMatchers.<Specification<AccountApplicationRightView>>any(),
            ArgumentMatchers.eq(Pageable.unpaged(Sort.by("name", "id"))));
    }

    @Test
    @DisplayName("findAllByAccountId should throw 404 when the caller cannot read the account")
    void testFindAllByAccountId_shouldThrowWhenAccountNotReadable() {
        var accountId = UUID.randomUUID();
        var notFound = new ApiException(HttpStatus.NOT_FOUND.value(), I18nMessage.of("error.account.not_found"));
        doThrow(notFound).when(accountService).existsById(userPrincipal, accountId);
        var filters = new AccountApplicationRightViewQueryFilterDto();

        var exception = assertThrows(ApiException.class,
            () -> service.findAllByAccountId(userPrincipal, accountId, filters, Pageable.unpaged()));

        assertSame(notFound, exception);
        verify(accountApplicationRightViewRepository, never()).readsAccountRights(any());
        verify(accountApplicationRightViewRepository, never()).findAll(
            ArgumentMatchers.<Specification<AccountApplicationRightView>>any(), ArgumentMatchers.any(Pageable.class));
    }

    @Test
    @DisplayName("findAllByAccountId should throw 404 when the caller reads the account but not its computed rights")
    void testFindAllByAccountId_shouldThrowWhenRightsNotReadable() {
        var accountId = UUID.randomUUID();
        when(accountApplicationRightViewRepository.readsAccountRights(accountId)).thenReturn(false);
        var filters = new AccountApplicationRightViewQueryFilterDto();

        var exception = assertThrows(ApiException.class,
            () -> service.findAllByAccountId(userPrincipal, accountId, filters, Pageable.unpaged()));

        assertEquals(HttpStatus.NOT_FOUND.value(), exception.getStatusCode());
        assertEquals("error.account.not_found", exception.getError().key());
        assertEquals(Map.of("id", accountId.toString()), exception.getError().context());
        verify(accountApplicationRightViewRepository, never()).findAll(
            ArgumentMatchers.<Specification<AccountApplicationRightView>>any(), ArgumentMatchers.any(Pageable.class));
    }

    @Test
    @DisplayName("findAllByApplicationId should restrict the computed rights to the application")
    void testFindAllByApplicationId_shouldRestrictToApplication() {
        var applicationId = UUID.randomUUID();
        var filters = new ApplicationAccountRightViewQueryFilterDto();
        var entity = ApplicationAccountRightView.builder().id(UUID.randomUUID()).applicationId(applicationId).build();
        when(applicationAccountRightViewRepository.readsApplicationRights(applicationId)).thenReturn(true);
        when(applicationAccountRightViewRepository.findAll(
            ArgumentMatchers.<Specification<ApplicationAccountRightView>>any(),
            ArgumentMatchers.any(Pageable.class)))
            .thenReturn(new PageImpl<>(List.of(entity)));

        var result = service.findAllByApplicationId(userPrincipal, applicationId, filters, List.of("developer", " "),
            "dupont", Pageable.unpaged());

        assertEquals(List.of(entity), result.getContent());
        assertEquals(List.of(applicationId.toString()), filters.getApplicationId());

        var inOrder = inOrder(rlsInterceptor, applicationService, applicationAccountRightViewRepository);
        inOrder.verify(rlsInterceptor).securize(userPrincipal);
        inOrder.verify(applicationService).existsById(userPrincipal, applicationId);
        inOrder.verify(applicationAccountRightViewRepository).readsApplicationRights(applicationId);
        inOrder.verify(applicationAccountRightViewRepository).findAll(
            ArgumentMatchers.<Specification<ApplicationAccountRightView>>any(), ArgumentMatchers.any(Pageable.class));
    }

    @Test
    @DisplayName("findAllByApplicationId should sort the accounts of the same value by last name, first name, email, "
        + "then identifier")
    void testFindAllByApplicationId_shouldAppendTheTieBreakSort() {
        var applicationId = UUID.randomUUID();
        when(applicationAccountRightViewRepository.readsApplicationRights(applicationId)).thenReturn(true);

        service.findAllByApplicationId(userPrincipal, applicationId, new ApplicationAccountRightViewQueryFilterDto(),
            null, null, PageRequest.of(2, 20, Sort.by("allow")));

        verify(applicationAccountRightViewRepository).findAll(
            ArgumentMatchers.<Specification<ApplicationAccountRightView>>any(),
            ArgumentMatchers.eq(PageRequest.of(2, 20, Sort.by("allow", "lastname", "firstname", "email", "id"))));
    }

    @Test
    @DisplayName("findAllByApplicationId should ignore the blank roles and the blank search")
    void testFindAllByApplicationId_shouldIgnoreBlankRolesAndSearch() {
        var applicationId = UUID.randomUUID();
        var specifications = ArgumentCaptor.<Specification<ApplicationAccountRightView>>captor();
        when(applicationAccountRightViewRepository.readsApplicationRights(applicationId)).thenReturn(true);

        service.findAllByApplicationId(userPrincipal, applicationId, new ApplicationAccountRightViewQueryFilterDto(),
            List.of(" ", ""), " ", Pageable.unpaged());
        service.findAllByApplicationId(userPrincipal, applicationId, new ApplicationAccountRightViewQueryFilterDto(),
            List.of(" ", "developer"), null, Pageable.unpaged());

        verify(applicationAccountRightViewRepository, times(2)).findAll(specifications.capture(),
            ArgumentMatchers.any(Pageable.class));
        assertInstanceOf(SpringQueryFilterSpecification.class, specifications.getAllValues().get(0));
        assertFalse(specifications.getAllValues().get(1) instanceof SpringQueryFilterSpecification);
    }

    @Test
    @DisplayName("findAllByApplicationId should throw 404 when the caller cannot read the application")
    void testFindAllByApplicationId_shouldThrowWhenApplicationNotReadable() {
        var applicationId = UUID.randomUUID();
        var notFound = new ApiException(HttpStatus.NOT_FOUND.value(), I18nMessage.of("error.application.not_found"));
        doThrow(notFound).when(applicationService).existsById(userPrincipal, applicationId);
        var filters = new ApplicationAccountRightViewQueryFilterDto();

        var exception = assertThrows(ApiException.class, () -> service.findAllByApplicationId(userPrincipal,
            applicationId, filters, null, null, Pageable.unpaged()));

        assertSame(notFound, exception);
        verify(applicationAccountRightViewRepository, never()).readsApplicationRights(any());
        verify(applicationAccountRightViewRepository, never()).findAll(
            ArgumentMatchers.<Specification<ApplicationAccountRightView>>any(), ArgumentMatchers.any(Pageable.class));
    }

    @Test
    @DisplayName("findAllByApplicationId should throw 404 when the caller reads the application but not the computed "
        + "rights on it")
    void testFindAllByApplicationId_shouldThrowWhenRightsNotReadable() {
        var applicationId = UUID.randomUUID();
        when(applicationAccountRightViewRepository.readsApplicationRights(applicationId)).thenReturn(false);
        var filters = new ApplicationAccountRightViewQueryFilterDto();

        var exception = assertThrows(ApiException.class, () -> service.findAllByApplicationId(userPrincipal,
            applicationId, filters, null, null, Pageable.unpaged()));

        assertEquals(HttpStatus.NOT_FOUND.value(), exception.getStatusCode());
        assertEquals("error.application.not_found", exception.getError().key());
        assertEquals(Map.of("id", applicationId.toString()), exception.getError().context());
        verify(applicationAccountRightViewRepository, never()).findAll(
            ArgumentMatchers.<Specification<ApplicationAccountRightView>>any(), ArgumentMatchers.any(Pageable.class));
    }
}
