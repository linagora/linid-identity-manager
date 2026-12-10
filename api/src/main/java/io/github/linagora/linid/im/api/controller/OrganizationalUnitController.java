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
import io.github.linagora.linid.im.api.model.manager.ManagerDTO;
import io.github.linagora.linid.im.api.model.manager.ManagerMapper;
import io.github.linagora.linid.im.api.model.manager.ManagerRecord;
import io.github.linagora.linid.im.api.model.manager.ManagerViewDTO;
import io.github.linagora.linid.im.api.model.organizationalunit.OrganizationalUnitAccountDTO;
import io.github.linagora.linid.im.api.model.organizationalunit.OrganizationalUnitAccountMapper;
import io.github.linagora.linid.im.api.model.organizationalunit.OrganizationalUnitAccountRecord;
import io.github.linagora.linid.im.api.model.organizationalunit.OrganizationalUnitAccountUpdateRecord;
import io.github.linagora.linid.im.api.model.organizationalunit.OrganizationalUnitAccountViewDTO;
import io.github.linagora.linid.im.api.model.organizationalunit.OrganizationalUnitDTO;
import io.github.linagora.linid.im.api.model.organizationalunit.OrganizationalUnitMapper;
import io.github.linagora.linid.im.api.model.organizationalunit.OrganizationalUnitReactivationRecord;
import io.github.linagora.linid.im.api.model.organizationalunit.OrganizationalUnitRecord;
import io.github.linagora.linid.im.api.model.organizationalunit.OrganizationalUnitSuspensionRecord;
import io.github.linagora.linid.im.api.model.organizationalunit.OrganizationalUnitViewDTO;
import io.github.linagora.linid.im.api.model.user.UserPrincipal;
import io.github.linagora.linid.im.api.persistence.model.ManagedResourceTypeEnum;
import io.github.linagora.linid.im.api.persistence.model.ManagerViewQueryFilterDto;
import io.github.linagora.linid.im.api.persistence.model.OrganizationalUnitAccountViewQueryFilterDto;
import io.github.linagora.linid.im.api.persistence.model.OrganizationalUnitViewQueryFilterDto;
import io.github.linagora.linid.im.api.service.AvatarService;
import io.github.linagora.linid.im.api.service.ManagerService;
import io.github.linagora.linid.im.api.service.OrganizationalUnitService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.media.Content;
import io.swagger.v3.oas.annotations.responses.ApiResponse;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;
import java.util.UUID;

/**
 * REST controller exposing organizational unit management endpoints.
 * <p>Provides operations for creating, retrieving, updating, listing,
 * and deleting organizational units.
 */
@Slf4j
@RestController
@RequestMapping("/organizational-units")
@RequiredArgsConstructor
@Tag(name = "Organizational units", description = "Organizational units management endpoints")
public class OrganizationalUnitController {

    /**
     * Service removing the avatar image of a deleted entity.
     */
    private final AvatarService avatarService;

    /**
     * Service handling organizational unit business logic.
     */
    private final OrganizationalUnitService service;

    /**
     * Mapper for entity-to-DTO conversion.
     */
    private final OrganizationalUnitMapper mapper;

    /**
     * Mapper for entity-to-DTO conversion.
     */
    private final OrganizationalUnitAccountMapper accountMapper;

    /**
     * Service handling the managers of the organizational units, groups and applications.
     */
    private final ManagerService managerService;

    /**
     * Mapper for manager entity-to-DTO conversion.
     */
    private final ManagerMapper managerMapper;

    /**
     * Resolver for paginated response HTTP status.
     */
    private final PagedResponseStatusResolver pagedResponseStatusResolver;

    /**
     * Creates a new organizational unit.
     *
     * @param userPrincipal      the authenticated user performing the operation
     * @param organizationalUnit the organizational unit payload
     * @return the created organizational unit
     */
    @PostMapping
    @Operation(summary = "Create a new organizational unit")
    @ApiResponse(responseCode = "201", description = "Organizational unit successfully created")
    @ApiResponse(responseCode = "400", description = "Invalid request body", content = @Content)
    @ApiResponse(responseCode = "403", description = "Caller not allowed to create this organizational unit",
        content = @Content)
    @ApiResponse(responseCode = "404", description = "Parent organizational unit not found", content = @Content)
    public ResponseEntity<OrganizationalUnitDTO> create(
        @AuthenticationPrincipal final UserPrincipal userPrincipal,
        @Valid @RequestBody final OrganizationalUnitRecord organizationalUnit) {
        log.info("[{}] Received POST request to create organizational unit with {}", userPrincipal.getEmail(),
            organizationalUnit);

        var entity = service.create(userPrincipal, organizationalUnit);

        return ResponseEntity.status(HttpStatus.CREATED).body(mapper.toDTO(entity));
    }

    /**
     * Retrieves organizational units using pagination and optional filtering.
     *
     * @param userPrincipal the authenticated user performing the operation
     * @param filters       the filtering criteria
     * @param pageable      pagination information
     * @return a paginated list of organizational units
     */
    @GetMapping
    @Operation(summary = "Get all organizational units with pagination and filtering")
    @ApiResponse(responseCode = "200", description = "Full list of organizational units")
    @ApiResponse(responseCode = "206", description = "Partial list of organizational units (more pages available)")
    public ResponseEntity<Page<OrganizationalUnitViewDTO>> findAll(
        @AuthenticationPrincipal final UserPrincipal userPrincipal,
        final OrganizationalUnitViewQueryFilterDto filters,
        final Pageable pageable) {
        log.info("[{}] Received GET request to list organizational units with filters {} and pageable {}",
            userPrincipal.getEmail(), filters, pageable);

        var page = service.findAll(userPrincipal, filters, pageable).map(mapper::toDTO);

        return pagedResponseStatusResolver.resolve(page);
    }

    /**
     * Retrieves an organizational unit by its identifier.
     *
     * @param userPrincipal the authenticated user performing the operation
     * @param id            the organizational unit identifier
     * @return the matching organizational unit
     */
    @GetMapping("/{id}")
    @Operation(summary = "Get an organizational unit by ID")
    @ApiResponse(responseCode = "200", description = "Organizational unit found")
    @ApiResponse(responseCode = "404", description = "Organizational unit not found", content = @Content)
    public ResponseEntity<OrganizationalUnitViewDTO> findById(
        @AuthenticationPrincipal final UserPrincipal userPrincipal,
        @PathVariable final UUID id) {
        log.info("[{}] Received GET request for organizational unit {}", userPrincipal.getEmail(), id);

        var entity = service.findViewById(userPrincipal, id);

        return ResponseEntity.ok(mapper.toDTO(entity));
    }

    /**
     * Retrieves organizational unit accounts using pagination and optional filtering.
     *
     * @param userPrincipal        the authenticated user performing the operation
     * @param organizationalUnitId the organizational unit identifier
     * @param filters              the filtering criteria
     * @param pageable             pagination information
     * @return the matching organizational unit
     */
    @GetMapping("/{organizationalUnitId}/accounts")
    @Operation(summary = "Get all organizational unit accounts with pagination and filtering")
    @ApiResponse(responseCode = "200", description = "Full list of organizational unit accounts")
    @ApiResponse(responseCode = "206",
        description = "Partial list of organizational unit accounts (more pages available)")
    public ResponseEntity<Page<OrganizationalUnitAccountViewDTO>> findAllAccounts(
        @AuthenticationPrincipal final UserPrincipal userPrincipal,
        @PathVariable final UUID organizationalUnitId,
        final OrganizationalUnitAccountViewQueryFilterDto filters,
        final Pageable pageable) {
        log.info("[{}] Received GET request for organizational unit {} accounts with {}", userPrincipal.getEmail(),
            organizationalUnitId, filters);

        service.existsById(userPrincipal, organizationalUnitId);

        filters.setOrganizationalUnitId(List.of(organizationalUnitId.toString()));

        var pages = service.findAllAccounts(userPrincipal, filters, pageable)
            .map(accountMapper::toDTO);

        return pagedResponseStatusResolver.resolve(pages);
    }

    /**
     * Attaches an account to an organizational unit.
     *
     * @param userPrincipal        the authenticated user performing the operation
     * @param organizationalUnitId the organizational unit identifier
     * @param record               the attachment payload (account identifier, role identifier and relationship
     *                             attributes)
     * @return the created relationship with HTTP 201 status
     */
    @PostMapping("/{organizationalUnitId}/accounts")
    @Operation(summary = "Attach an account to an organizational unit with a functional role")
    @ApiResponse(responseCode = "201", description = "Account successfully attached")
    @ApiResponse(responseCode = "400", description = "Invalid request body or account already attached",
        content = @Content)
    @ApiResponse(responseCode = "403", description = "Caller not allowed to attach this account", content = @Content)
    @ApiResponse(responseCode = "404", description = "Organizational unit, account or role not found",
        content = @Content)
    public ResponseEntity<OrganizationalUnitAccountDTO> attachAccount(
        @AuthenticationPrincipal final UserPrincipal userPrincipal,
        @PathVariable final UUID organizationalUnitId,
        @Valid @RequestBody final OrganizationalUnitAccountRecord record) {
        log.info("[{}] Received POST request to attach account to organizational unit {} with {}",
            userPrincipal.getEmail(), organizationalUnitId, record);
        var entity = service.attachAccount(userPrincipal, organizationalUnitId, record);
        return ResponseEntity.status(HttpStatus.CREATED).body(accountMapper.toDTO(entity));
    }

    /**
     * Updates the relationship attributes between an account and an organizational unit.
     *
     * @param userPrincipal        the authenticated user performing the operation
     * @param organizationalUnitId the organizational unit identifier
     * @param accountId            the attached account identifier
     * @param record               the update payload (relationship attributes)
     * @return the updated relationship
     */
    @PutMapping("/{organizationalUnitId}/accounts/{accountId}")
    @Operation(summary = "Update the relationship between an account and an organizational unit")
    @ApiResponse(responseCode = "200", description = "Relationship successfully updated")
    @ApiResponse(responseCode = "400", description = "Invalid request body", content = @Content)
    @ApiResponse(responseCode = "403", description = "Caller not allowed to change this account relationship",
        content = @Content)
    @ApiResponse(responseCode = "404",
        description = "Organizational unit not found, account not attached or functional role not found",
        content = @Content)
    public ResponseEntity<OrganizationalUnitAccountDTO> updateAccountRelation(
        @AuthenticationPrincipal final UserPrincipal userPrincipal,
        @PathVariable final UUID organizationalUnitId,
        @PathVariable final UUID accountId,
        @Valid @RequestBody final OrganizationalUnitAccountUpdateRecord record) {
        log.info("[{}] Received PUT request to update relationship between organizational unit {} and account {} "
            + "with {}", userPrincipal.getEmail(), organizationalUnitId, accountId, record);
        var entity = service.updateAccountRelation(userPrincipal, organizationalUnitId, accountId, record);
        return ResponseEntity.ok(accountMapper.toDTO(entity));
    }

    /**
     * Detaches an account from an organizational unit.
     *
     * @param userPrincipal        the authenticated user performing the operation
     * @param organizationalUnitId the organizational unit identifier
     * @param accountId            the attached account identifier
     * @return an empty response with HTTP 204 status
     */
    @DeleteMapping("/{organizationalUnitId}/accounts/{accountId}")
    @Operation(summary = "Detach an account from an organizational unit")
    @ApiResponse(responseCode = "204", description = "Account successfully detached")
    @ApiResponse(responseCode = "403", description = "Caller not allowed to detach this account", content = @Content)
    @ApiResponse(responseCode = "404", description = "Organizational unit not found or account not attached",
        content = @Content)
    public ResponseEntity<Void> detachAccount(
        @AuthenticationPrincipal final UserPrincipal userPrincipal,
        @PathVariable final UUID organizationalUnitId,
        @PathVariable final UUID accountId) {
        log.info("[{}] Received DELETE request to detach account {} from organizational unit {}",
            userPrincipal.getEmail(), accountId, organizationalUnitId);
        service.detachAccount(userPrincipal, organizationalUnitId, accountId);
        return ResponseEntity.noContent().build();
    }

    /**
     * Retrieves the managers of an organizational unit using pagination and optional filtering.
     *
     * @param userPrincipal        the authenticated user performing the operation
     * @param organizationalUnitId the organizational unit identifier
     * @param filters              the filtering criteria
     * @param pageable             pagination information
     * @return the matching managers
     */
    @GetMapping("/{organizationalUnitId}/managers")
    @Operation(summary = "Get all organizational unit managers with pagination and filtering")
    @ApiResponse(responseCode = "200", description = "Full list of organizational unit managers")
    @ApiResponse(responseCode = "206",
        description = "Partial list of organizational unit managers (more pages available)")
    @ApiResponse(responseCode = "404", description = "Organizational unit not found", content = @Content)
    public ResponseEntity<Page<ManagerViewDTO>> findAllManagers(
        @AuthenticationPrincipal final UserPrincipal userPrincipal,
        @PathVariable final UUID organizationalUnitId,
        final ManagerViewQueryFilterDto filters,
        final Pageable pageable) {
        log.info("[{}] Received GET request for organizational unit {} managers with {}", userPrincipal.getEmail(),
            organizationalUnitId, filters);

        var pages = managerService.findAll(userPrincipal, ManagedResourceTypeEnum.ORGANIZATIONAL_UNIT,
                organizationalUnitId, filters, pageable)
            .map(managerMapper::toDTO);

        return pagedResponseStatusResolver.resolve(pages);
    }

    /**
     * Adds a manager to an organizational unit.
     *
     * @param userPrincipal        the authenticated user performing the operation
     * @param organizationalUnitId the organizational unit identifier
     * @param record               the payload holding the identifier of the account to add as a manager
     * @return the created manager with HTTP 201 status
     */
    @PostMapping("/{organizationalUnitId}/managers")
    @Operation(summary = "Add a manager to an organizational unit")
    @ApiResponse(responseCode = "201", description = "Manager successfully added")
    @ApiResponse(responseCode = "400", description = "Invalid request body or account already manager",
        content = @Content)
    @ApiResponse(responseCode = "403", description = "Caller not allowed to name this manager", content = @Content)
    @ApiResponse(responseCode = "404", description = "Organizational unit or account not found",
        content = @Content)
    public ResponseEntity<ManagerDTO> addManager(
        @AuthenticationPrincipal final UserPrincipal userPrincipal,
        @PathVariable final UUID organizationalUnitId,
        @Valid @RequestBody final ManagerRecord record) {
        log.info("[{}] Received POST request to add a manager to organizational unit {} with {}",
            userPrincipal.getEmail(), organizationalUnitId, record);
        var entity = managerService.add(userPrincipal, ManagedResourceTypeEnum.ORGANIZATIONAL_UNIT,
            organizationalUnitId, record);
        return ResponseEntity.status(HttpStatus.CREATED).body(managerMapper.toDTO(entity));
    }

    /**
     * Removes a manager from an organizational unit.
     *
     * @param userPrincipal        the authenticated user performing the operation
     * @param organizationalUnitId the organizational unit identifier
     * @param accountId            the manager account identifier
     * @return an empty response with HTTP 204 status
     */
    @DeleteMapping("/{organizationalUnitId}/managers/{accountId}")
    @Operation(summary = "Remove a manager from an organizational unit")
    @ApiResponse(responseCode = "204", description = "Manager successfully removed")
    @ApiResponse(responseCode = "403", description = "Caller not allowed to remove this manager", content = @Content)
    @ApiResponse(responseCode = "404", description = "Organizational unit or manager not found",
        content = @Content)
    public ResponseEntity<Void> removeManager(
        @AuthenticationPrincipal final UserPrincipal userPrincipal,
        @PathVariable final UUID organizationalUnitId,
        @PathVariable final UUID accountId) {
        log.info("[{}] Received DELETE request to remove manager {} from organizational unit {}",
            userPrincipal.getEmail(), accountId, organizationalUnitId);
        managerService.remove(userPrincipal, ManagedResourceTypeEnum.ORGANIZATIONAL_UNIT, organizationalUnitId,
            accountId);
        return ResponseEntity.noContent().build();
    }

    /**
     * Updates an existing organizational unit.
     *
     * @param userPrincipal the authenticated user performing the operation
     * @param id            the organizational unit identifier
     * @param record        the updated organizational unit payload
     * @return the updated organizational unit
     */
    @PutMapping("/{id}")
    @Operation(summary = "Update the organizational unit")
    @ApiResponse(responseCode = "200", description = "Organizational unit successfully updated")
    @ApiResponse(responseCode = "400", description = "Invalid request body", content = @Content)
    @ApiResponse(responseCode = "403", description = "Caller not allowed to change this organizational unit",
        content = @Content)
    @ApiResponse(responseCode = "404", description = "Organizational unit not found", content = @Content)
    public ResponseEntity<OrganizationalUnitDTO> update(
        @AuthenticationPrincipal final UserPrincipal userPrincipal,
        @PathVariable final UUID id,
        @Valid @RequestBody final OrganizationalUnitRecord record) {
        log.info("[{}] Received PUT request for organizational unit {} with {}", userPrincipal.getEmail(), id, record);
        var entity = service.update(userPrincipal, id, record);
        return ResponseEntity.ok(mapper.toDTO(entity));
    }

    /**
     * Suspends an organizational unit (immediate or scheduled suspension).
     *
     * @param userPrincipal the authenticated user performing the operation
     * @param id            the organizational unit identifier
     * @param record        the suspension request (suspension period and reason fields)
     * @return the updated organizational unit including its embedded status
     */
    @PutMapping("/{id}/status/suspend")
    @Operation(summary = "Suspend an organizational unit (immediate or scheduled)")
    @ApiResponse(responseCode = "200", description = "Organizational unit successfully suspended")
    @ApiResponse(responseCode = "400", description = "Invalid request body", content = @Content)
    @ApiResponse(responseCode = "403", description = "Caller not allowed to change this organizational unit",
        content = @Content)
    @ApiResponse(responseCode = "404", description = "Organizational unit not found", content = @Content)
    public ResponseEntity<OrganizationalUnitViewDTO> suspend(
        @AuthenticationPrincipal final UserPrincipal userPrincipal,
        @PathVariable final UUID id,
        @Valid @RequestBody final OrganizationalUnitSuspensionRecord record) {
        log.info("[{}] Received PUT request for organizational unit {} to suspend with {}",
            userPrincipal.getEmail(), id, record);
        var view = service.suspend(userPrincipal, id, record);
        return ResponseEntity.ok(mapper.toDTO(view));
    }

    /**
     * Reactivates an organizational unit (lifts its suspension).
     *
     * @param userPrincipal the authenticated user performing the operation
     * @param id            the organizational unit identifier
     * @param record        the reactivation request (mandatory justification comment)
     * @return the updated organizational unit including its embedded status
     */
    @PutMapping("/{id}/status/reactivate")
    @Operation(summary = "Reactivate an organizational unit (lifts its suspension)")
    @ApiResponse(responseCode = "200", description = "Organizational unit successfully reactivated")
    @ApiResponse(responseCode = "400", description = "Invalid request body", content = @Content)
    @ApiResponse(responseCode = "403", description = "Caller not allowed to change this organizational unit",
        content = @Content)
    @ApiResponse(responseCode = "404", description = "Organizational unit not found", content = @Content)
    public ResponseEntity<OrganizationalUnitViewDTO> reactivate(
        @AuthenticationPrincipal final UserPrincipal userPrincipal,
        @PathVariable final UUID id,
        @Valid @RequestBody final OrganizationalUnitReactivationRecord record) {
        log.info("[{}] Received PUT request for organizational unit {} to reactivate with {}",
            userPrincipal.getEmail(), id, record);
        var view = service.reactivate(userPrincipal, id, record);
        return ResponseEntity.ok(mapper.toDTO(view));
    }

    /**
     * Deletes an organizational unit by its identifier.
     *
     * @param userPrincipal the authenticated user performing the operation
     * @param id            the organizational unit identifier
     * @return an empty response with HTTP 204 status
     */
    @DeleteMapping("/{id}")
    @Operation(summary = "Delete an organizational unit by ID")
    @ApiResponse(responseCode = "204", description = "Organizational unit successfully deleted")
    @ApiResponse(responseCode = "403", description = "Caller not allowed to delete this organizational unit",
        content = @Content)
    @ApiResponse(responseCode = "404", description = "Organizational unit not found", content = @Content)
    public ResponseEntity<Void> deleteById(
        @AuthenticationPrincipal final UserPrincipal userPrincipal,
        @PathVariable final UUID id) {
        log.info("[{}] Received DELETE request for organizational unit {}", userPrincipal.getEmail(), id);
        service.deleteById(userPrincipal, id);
        avatarService.deleteQuietly(AvatarEntity.ORGANIZATIONAL_UNITS, id);
        return ResponseEntity.noContent().build();
    }
}
