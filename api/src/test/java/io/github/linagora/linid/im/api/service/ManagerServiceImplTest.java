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

import io.github.linagora.linid.im.api.model.manager.ManagerRecord;
import io.github.linagora.linid.im.api.model.user.UserPrincipal;
import io.github.linagora.linid.im.api.persistence.interceptor.RlsInterceptor;
import io.github.linagora.linid.im.api.persistence.model.ManagedResourceTypeEnum;
import io.github.linagora.linid.im.api.persistence.model.Manager;
import io.github.linagora.linid.im.api.persistence.model.ManagerView;
import io.github.linagora.linid.im.api.persistence.model.ManagerViewQueryFilterDto;
import io.github.linagora.linid.im.api.persistence.repository.ManagerRepository;
import io.github.linagora.linid.im.api.persistence.repository.ManagerViewRepository;
import io.github.linagora.linid.im.corelib.exception.ApiException;
import io.github.linagora.linid.im.corelib.i18n.I18nMessage;
import org.hibernate.exception.ConstraintViolationException;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.extension.ExtendWith;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.EnumSource;
import org.mockito.ArgumentCaptor;
import org.mockito.ArgumentMatchers;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.Mockito;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.data.domain.PageImpl;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.domain.Specification;

import java.sql.SQLException;
import java.util.Arrays;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertSame;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.inOrder;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
@DisplayName("Test class: ManagerServiceImpl")
class ManagerServiceImplTest {

    @Mock
    private ManagerRepository managerRepository;

    @Mock
    private ManagerViewRepository managerViewRepository;

    @Mock
    private OrganizationalUnitService organizationalUnitService;

    @Mock
    private GroupService groupService;

    @Mock
    private ApplicationService applicationService;

    @Mock
    private AccountService accountService;

    @Mock
    private RlsInterceptor rlsInterceptor;

    @InjectMocks
    private ManagerServiceImpl service;

    private UserPrincipal userPrincipal;

    private UUID resourceId;

    private UUID accountId;

    @BeforeEach
    void setUp() {
        userPrincipal = new UserPrincipal();
        userPrincipal.setId(UUID.randomUUID());
        userPrincipal.setEmail("admin@example.com");
        resourceId = UUID.randomUUID();
        accountId = UUID.randomUUID();
    }

    @ParameterizedTest
    @EnumSource(ManagedResourceTypeEnum.class)
    @DisplayName("findAll should check the resource, filter on it and delegate to the manager view repository")
    void testFindAll_shouldFilterOnResource(final ManagedResourceTypeEnum type) {
        var entity = ManagerView.builder().id(UUID.randomUUID()).resourceType(type).resourceId(resourceId).build();
        var filters = new ManagerViewQueryFilterDto();
        when(managerViewRepository.findAll(
            ArgumentMatchers.<Specification<ManagerView>>any(), ArgumentMatchers.any(Pageable.class)))
            .thenReturn(new PageImpl<>(List.of(entity)));

        var result = service.findAll(userPrincipal, type, resourceId, filters, Pageable.unpaged());

        assertEquals(1, result.getTotalElements());
        assertSame(entity, result.getContent().getFirst());
        assertEquals(List.of(resourceId.toString()), filters.getResourceId());
        verifyOnlyResourceChecked(type);

        var inOrder = inOrder(rlsInterceptor, domainService(type), managerViewRepository);
        inOrder.verify(rlsInterceptor).securize(userPrincipal);
        verifyResourceChecked(inOrder::verify, type);
        inOrder.verify(managerViewRepository).findAll(
            ArgumentMatchers.<Specification<ManagerView>>any(), ArgumentMatchers.any(Pageable.class));
    }

    @ParameterizedTest
    @EnumSource(ManagedResourceTypeEnum.class)
    @DisplayName("findAll should replace a resourceId filter sent by the client with the resource of the path")
    void testFindAll_shouldReplaceResourceFilterOfClient(final ManagedResourceTypeEnum type) {
        var filters = new ManagerViewQueryFilterDto();
        filters.setResourceId(List.of(UUID.randomUUID().toString(), resourceId.toString()));
        when(managerViewRepository.findAll(
            ArgumentMatchers.<Specification<ManagerView>>any(), ArgumentMatchers.any(Pageable.class)))
            .thenReturn(new PageImpl<>(List.of()));

        service.findAll(userPrincipal, type, resourceId, filters, Pageable.unpaged());

        assertEquals(List.of(resourceId.toString()), filters.getResourceId());
    }

    @ParameterizedTest
    @EnumSource(ManagedResourceTypeEnum.class)
    @DisplayName("findAll should throw the 404 of the resource when it does not exist")
    void testFindAll_shouldThrowWhenResourceAbsent(final ManagedResourceTypeEnum type) {
        resourceAbsent(type);
        var filters = new ManagerViewQueryFilterDto();
        var pageable = Pageable.unpaged();

        var exception = assertThrows(ApiException.class,
            () -> service.findAll(userPrincipal, type, resourceId, filters, pageable));

        assertEquals(404, exception.getStatusCode());
        assertEquals(resourceNotFoundKey(type), exception.getError().key());
        verify(managerViewRepository, never()).findAll(
            ArgumentMatchers.<Specification<ManagerView>>any(), ArgumentMatchers.any(Pageable.class));
    }

    @ParameterizedTest
    @EnumSource(ManagedResourceTypeEnum.class)
    @DisplayName("add should store the resource in the column of its type, with the authenticated user as author")
    void testAdd_shouldPersistManager(final ManagedResourceTypeEnum type) {
        when(managerRepository.existsByResourceTypeAndResourceIdAndAccountId(type, resourceId, accountId))
            .thenReturn(false);
        when(managerRepository.saveAndFlush(any())).thenAnswer(invocation -> invocation.getArgument(0));

        var result = service.add(userPrincipal, type, resourceId, new ManagerRecord(accountId));

        var captor = ArgumentCaptor.forClass(Manager.class);
        verify(managerRepository).saveAndFlush(captor.capture());
        var manager = captor.getValue();
        assertSame(manager, result);
        assertEquals(type == ManagedResourceTypeEnum.ORGANIZATIONAL_UNIT ? resourceId : null,
            manager.getOrganizationalUnitId());
        assertEquals(type == ManagedResourceTypeEnum.GROUP ? resourceId : null, manager.getGroupId());
        assertEquals(type == ManagedResourceTypeEnum.APPLICATION ? resourceId : null, manager.getApplicationId());
        assertEquals(accountId, manager.getAccountId());
        assertEquals(userPrincipal.getId(), manager.getCreatedBy());
        assertEquals(userPrincipal.getId(), manager.getUpdatedBy());
        // Generated by the database.
        assertNull(manager.getResourceType());
        assertNull(manager.getResourceId());
        verifyOnlyResourceChecked(type);

        var inOrder = inOrder(rlsInterceptor, domainService(type), accountService, managerRepository);
        inOrder.verify(rlsInterceptor).securize(userPrincipal);
        verifyResourceChecked(inOrder::verify, type);
        inOrder.verify(accountService).existsAsReference(userPrincipal, accountId);
        inOrder.verify(managerRepository).existsByResourceTypeAndResourceIdAndAccountId(type, resourceId, accountId);
        inOrder.verify(managerRepository).saveAndFlush(manager);
    }

    @ParameterizedTest
    @EnumSource(ManagedResourceTypeEnum.class)
    @DisplayName("add should throw the 404 of the resource when it does not exist")
    void testAdd_shouldThrowWhenResourceAbsent(final ManagedResourceTypeEnum type) {
        resourceAbsent(type);
        var managerRecord = new ManagerRecord(accountId);

        var exception = assertThrows(ApiException.class,
            () -> service.add(userPrincipal, type, resourceId, managerRecord));

        assertEquals(404, exception.getStatusCode());
        assertEquals(resourceNotFoundKey(type), exception.getError().key());
        verify(accountService, never()).existsAsReference(any(), any());
        verify(managerRepository, never()).saveAndFlush(any());
    }

    @ParameterizedTest
    @EnumSource(ManagedResourceTypeEnum.class)
    @DisplayName("add should throw a 404 when the account does not exist")
    void testAdd_shouldThrowWhenAccountAbsent(final ManagedResourceTypeEnum type) {
        doThrow(new ApiException(404, I18nMessage.of("error.account.not_found")))
            .when(accountService).existsAsReference(userPrincipal, accountId);
        var managerRecord = new ManagerRecord(accountId);

        var exception = assertThrows(ApiException.class,
            () -> service.add(userPrincipal, type, resourceId, managerRecord));

        assertEquals(404, exception.getStatusCode());
        assertEquals("error.account.not_found", exception.getError().key());
        verify(managerRepository, never()).saveAndFlush(any());
    }

    @ParameterizedTest
    @EnumSource(ManagedResourceTypeEnum.class)
    @DisplayName("add should throw the 400 of the resource type when the account is already a manager")
    void testAdd_shouldThrowWhenAlreadyManager(final ManagedResourceTypeEnum type) {
        when(managerRepository.existsByResourceTypeAndResourceIdAndAccountId(type, resourceId, accountId))
            .thenReturn(true);
        var managerRecord = new ManagerRecord(accountId);

        var exception = assertThrows(ApiException.class,
            () -> service.add(userPrincipal, type, resourceId, managerRecord));

        assertEquals(400, exception.getStatusCode());
        assertEquals(alreadyExistsKey(type), exception.getError().key());
        assertEquals(Map.of("id", accountId.toString()), exception.getError().context());
        verify(managerRepository, never()).saveAndFlush(any());
    }

    @ParameterizedTest
    @EnumSource(ManagedResourceTypeEnum.class)
    @DisplayName("add should throw the 400 of the resource type when a concurrent request added the same manager")
    void testAdd_shouldThrowWhenManagerAddedConcurrently(final ManagedResourceTypeEnum type) {
        when(managerRepository.existsByResourceTypeAndResourceIdAndAccountId(type, resourceId, accountId))
            .thenReturn(false);
        doThrow(new DataIntegrityViolationException("uk_managers_resource_type_resource_id_act_id",
            new SQLException("duplicate key value violates unique constraint", "23505")))
            .when(managerRepository).saveAndFlush(any());
        var managerRecord = new ManagerRecord(accountId);

        var exception = assertThrows(ApiException.class,
            () -> service.add(userPrincipal, type, resourceId, managerRecord));

        assertEquals(400, exception.getStatusCode());
        assertEquals(alreadyExistsKey(type), exception.getError().key());
        assertEquals(Map.of("id", accountId.toString()), exception.getError().context());
    }

    @ParameterizedTest
    @EnumSource(ManagedResourceTypeEnum.class)
    @DisplayName("add should throw the 404 of the resource when a concurrent request deleted it")
    void testAdd_shouldThrowWhenResourceDeletedConcurrently(final ManagedResourceTypeEnum type) {
        when(managerRepository.existsByResourceTypeAndResourceIdAndAccountId(type, resourceId, accountId))
            .thenReturn(false);
        // The checks pass, but a concurrent request deletes the resource before the flush.
        doThrow(foreignKeyViolation(foreignKey(type))).when(managerRepository).saveAndFlush(any());
        var managerRecord = new ManagerRecord(accountId);

        var exception = assertThrows(ApiException.class,
            () -> service.add(userPrincipal, type, resourceId, managerRecord));

        assertEquals(404, exception.getStatusCode());
        assertEquals(resourceNotFoundKey(type), exception.getError().key());
        assertEquals(Map.of("id", resourceId.toString()), exception.getError().context());
    }

    @ParameterizedTest
    @EnumSource(ManagedResourceTypeEnum.class)
    @DisplayName("add should throw the 404 of the account when a concurrent request deleted it")
    void testAdd_shouldThrowWhenAccountDeletedConcurrently(final ManagedResourceTypeEnum type) {
        when(managerRepository.existsByResourceTypeAndResourceIdAndAccountId(type, resourceId, accountId))
            .thenReturn(false);
        doThrow(foreignKeyViolation("managers_act_id_fkey")).when(managerRepository).saveAndFlush(any());
        var managerRecord = new ManagerRecord(accountId);

        var exception = assertThrows(ApiException.class,
            () -> service.add(userPrincipal, type, resourceId, managerRecord));

        assertEquals(404, exception.getStatusCode());
        assertEquals("error.account.not_found", exception.getError().key());
        assertEquals(Map.of("id", accountId.toString()), exception.getError().context());
    }

    @ParameterizedTest
    @EnumSource(ManagedResourceTypeEnum.class)
    @DisplayName("add should rethrow a foreign key violation on the column of another resource type")
    void testAdd_shouldRethrowForeignKeyViolationOfAnotherType(final ManagedResourceTypeEnum type) {
        var otherType = Arrays.stream(ManagedResourceTypeEnum.values()).filter(t -> t != type).findFirst()
            .orElseThrow();
        when(managerRepository.existsByResourceTypeAndResourceIdAndAccountId(type, resourceId, accountId))
            .thenReturn(false);
        var violation = foreignKeyViolation(foreignKey(otherType));
        doThrow(violation).when(managerRepository).saveAndFlush(any());
        var managerRecord = new ManagerRecord(accountId);

        var exception = assertThrows(DataIntegrityViolationException.class,
            () -> service.add(userPrincipal, type, resourceId, managerRecord));

        assertSame(violation, exception);
    }

    @ParameterizedTest
    @EnumSource(ManagedResourceTypeEnum.class)
    @DisplayName("add should rethrow a foreign key violation whose constraint is not known")
    void testAdd_shouldRethrowUnknownForeignKeyViolation(final ManagedResourceTypeEnum type) {
        when(managerRepository.existsByResourceTypeAndResourceIdAndAccountId(type, resourceId, accountId))
            .thenReturn(false);
        var violation = new DataIntegrityViolationException("foreign key",
            new SQLException("insert or update violates foreign key constraint", "23503"));
        doThrow(violation).when(managerRepository).saveAndFlush(any());
        var managerRecord = new ManagerRecord(accountId);

        var exception = assertThrows(DataIntegrityViolationException.class,
            () -> service.add(userPrincipal, type, resourceId, managerRecord));

        assertSame(violation, exception);
    }

    @ParameterizedTest
    @EnumSource(ManagedResourceTypeEnum.class)
    @DisplayName("add should rethrow the database rejections other than a manager added or a reference deleted")
    void testAdd_shouldRethrowOtherIntegrityViolations(final ManagedResourceTypeEnum type) {
        when(managerRepository.existsByResourceTypeAndResourceIdAndAccountId(type, resourceId, accountId))
            .thenReturn(false);
        var violation = new DataIntegrityViolationException("not null",
            new SQLException("null value in column \"created_by\" violates not-null constraint", "23502"));
        doThrow(violation).when(managerRepository).saveAndFlush(any());
        var managerRecord = new ManagerRecord(accountId);

        var exception = assertThrows(DataIntegrityViolationException.class,
            () -> service.add(userPrincipal, type, resourceId, managerRecord));

        assertSame(violation, exception);
    }

    @ParameterizedTest
    @EnumSource(ManagedResourceTypeEnum.class)
    @DisplayName("remove should delete the manager record of the resource")
    void testRemove_shouldDeleteManager(final ManagedResourceTypeEnum type) {
        var manager = Manager.builder().id(UUID.randomUUID()).accountId(accountId).build();
        when(managerRepository.findByResourceTypeAndResourceIdAndAccountId(type, resourceId, accountId))
            .thenReturn(Optional.of(manager));
        when(managerRepository.deleteManagerById(manager.getId())).thenReturn(1);

        service.remove(userPrincipal, type, resourceId, accountId);

        verifyOnlyResourceChecked(type);
        var inOrder = inOrder(rlsInterceptor, domainService(type), managerRepository);
        inOrder.verify(rlsInterceptor).securize(userPrincipal);
        verifyResourceChecked(inOrder::verify, type);
        inOrder.verify(managerRepository).deleteManagerById(manager.getId());
        verify(managerRepository, never()).existsById(any());
    }

    @ParameterizedTest
    @EnumSource(ManagedResourceTypeEnum.class)
    @DisplayName("remove should throw the 404 of the resource type when a concurrent request removed the manager")
    void testRemove_shouldThrowWhenManagerRemovedConcurrently(final ManagedResourceTypeEnum type) {
        var manager = Manager.builder().id(UUID.randomUUID()).accountId(accountId).build();
        when(managerRepository.findByResourceTypeAndResourceIdAndAccountId(type, resourceId, accountId))
            .thenReturn(Optional.of(manager));
        // The lookup finds the manager, but a concurrent request removes it first: the delete matches no row.
        when(managerRepository.deleteManagerById(manager.getId())).thenReturn(0);
        when(managerRepository.existsById(manager.getId())).thenReturn(false);

        var exception = assertThrows(ApiException.class,
            () -> service.remove(userPrincipal, type, resourceId, accountId));

        assertEquals(404, exception.getStatusCode());
        assertEquals(managerNotFoundKey(type), exception.getError().key());
        assertEquals(Map.of("id", accountId.toString()), exception.getError().context());
    }

    @ParameterizedTest
    @EnumSource(ManagedResourceTypeEnum.class)
    @DisplayName("remove should throw 403 when the policies forbid the caller to remove a manager they can read")
    void testRemove_shouldThrow403WhenRemovalForbidden(final ManagedResourceTypeEnum type) {
        var manager = Manager.builder().id(UUID.randomUUID()).accountId(accountId).build();
        when(managerRepository.findByResourceTypeAndResourceIdAndAccountId(type, resourceId, accountId))
            .thenReturn(Optional.of(manager));
        // The delete matches no row while the manager is still there: a policy forbids it.
        when(managerRepository.deleteManagerById(manager.getId())).thenReturn(0);
        when(managerRepository.existsById(manager.getId())).thenReturn(true);

        var exception = assertThrows(ApiException.class,
            () -> service.remove(userPrincipal, type, resourceId, accountId));

        assertEquals(403, exception.getStatusCode());
        assertEquals("error.access.denied", exception.getError().key());
    }

    @ParameterizedTest
    @EnumSource(ManagedResourceTypeEnum.class)
    @DisplayName("remove should throw the 404 of the resource when it does not exist")
    void testRemove_shouldThrowWhenResourceAbsent(final ManagedResourceTypeEnum type) {
        resourceAbsent(type);

        var exception = assertThrows(ApiException.class,
            () -> service.remove(userPrincipal, type, resourceId, accountId));

        assertEquals(404, exception.getStatusCode());
        assertEquals(resourceNotFoundKey(type), exception.getError().key());
        verify(managerRepository, never()).deleteManagerById(any());
    }

    @ParameterizedTest
    @EnumSource(ManagedResourceTypeEnum.class)
    @DisplayName("remove should throw the 404 of the resource type when the account is not a manager")
    void testRemove_shouldThrowWhenNotManager(final ManagedResourceTypeEnum type) {
        when(managerRepository.findByResourceTypeAndResourceIdAndAccountId(type, resourceId, accountId))
            .thenReturn(Optional.empty());

        var exception = assertThrows(ApiException.class,
            () -> service.remove(userPrincipal, type, resourceId, accountId));

        assertEquals(404, exception.getStatusCode());
        assertEquals(managerNotFoundKey(type), exception.getError().key());
        assertEquals(Map.of("id", accountId.toString()), exception.getError().context());
        verify(managerRepository, never()).deleteManagerById(any());
    }

    /**
     * Gives the domain service mock checking the existence of the resources of a type.
     */
    private Object domainService(final ManagedResourceTypeEnum type) {
        return switch (type) {
            case ORGANIZATIONAL_UNIT -> organizationalUnitService;
            case GROUP -> groupService;
            case APPLICATION -> applicationService;
        };
    }

    /**
     * Verifies the existence check of the resource with the given verification mode (plain or in order).
     */
    private void verifyResourceChecked(final Verifier verifier, final ManagedResourceTypeEnum type) {
        Runnable verification = switch (type) {
            case ORGANIZATIONAL_UNIT -> () -> verifier.verify(organizationalUnitService)
                .existsById(userPrincipal, resourceId);
            case GROUP -> () -> verifier.verify(groupService).existsById(userPrincipal, resourceId);
            case APPLICATION -> () -> verifier.verify(applicationService).existsById(userPrincipal, resourceId);
        };
        verification.run();
    }

    /**
     * Verifies that the domain service of the resource type checked the resource, and that no other one was used.
     */
    private void verifyOnlyResourceChecked(final ManagedResourceTypeEnum type) {
        verifyResourceChecked(Mockito::verify, type);
        Arrays.stream(ManagedResourceTypeEnum.values())
            .filter(other -> other != type)
            .forEach(other -> Mockito.verifyNoInteractions(domainService(other)));
    }

    /**
     * Makes the domain service of the resource type reject the resource as missing.
     */
    private void resourceAbsent(final ManagedResourceTypeEnum type) {
        var notFound = new ApiException(404, I18nMessage.of(resourceNotFoundKey(type)));
        Runnable stub = switch (type) {
            case ORGANIZATIONAL_UNIT -> () -> doThrow(notFound).when(organizationalUnitService)
                .existsById(userPrincipal, resourceId);
            case GROUP -> () -> doThrow(notFound).when(groupService).existsById(userPrincipal, resourceId);
            case APPLICATION -> () -> doThrow(notFound).when(applicationService).existsById(userPrincipal, resourceId);
        };
        stub.run();
    }

    private static String resourceNotFoundKey(final ManagedResourceTypeEnum type) {
        return switch (type) {
            case ORGANIZATIONAL_UNIT -> "error.organizational.unit.not_found";
            case GROUP -> "error.group.not_found";
            case APPLICATION -> "error.application.not_found";
        };
    }

    private static String alreadyExistsKey(final ManagedResourceTypeEnum type) {
        return switch (type) {
            case ORGANIZATIONAL_UNIT -> "error.organizational.unit.manager.already_exists";
            case GROUP -> "error.group.manager.already_exists";
            case APPLICATION -> "error.application_manager.already_exists";
        };
    }

    private static String managerNotFoundKey(final ManagedResourceTypeEnum type) {
        return switch (type) {
            case ORGANIZATIONAL_UNIT -> "error.organizational.unit.manager.not_found";
            case GROUP -> "error.group.manager.not_found";
            case APPLICATION -> "error.application_manager.not_found";
        };
    }

    private static String foreignKey(final ManagedResourceTypeEnum type) {
        return switch (type) {
            case ORGANIZATIONAL_UNIT -> "managers_oun_id_fkey";
            case GROUP -> "managers_grp_id_fkey";
            case APPLICATION -> "managers_app_id_fkey";
        };
    }

    private static DataIntegrityViolationException foreignKeyViolation(final String constraint) {
        var sqlException = new SQLException("insert or update on table \"managers\" violates "
            + "foreign key constraint \"" + constraint + "\"", "23503");
        return new DataIntegrityViolationException("foreign key",
            new ConstraintViolationException("could not execute statement", sqlException, constraint));
    }

    /**
     * Verification mode of a mock: {@code Mockito::verify} or {@code InOrder::verify}.
     */
    @FunctionalInterface
    private interface Verifier {

        /**
         * Starts the verification of a call on the given mock.
         *
         * @param mock the mock to verify
         * @param <T>  the type of the mock
         * @return the mock in verification mode
         */
        <T> T verify(T mock);
    }
}
