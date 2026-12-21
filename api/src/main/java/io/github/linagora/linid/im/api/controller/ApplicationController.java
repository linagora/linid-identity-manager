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

import io.github.linagora.linid.im.api.model.application.ApplicationAccountRightDTO;
import io.github.linagora.linid.im.api.model.application.ApplicationAccountRightMapper;
import io.github.linagora.linid.im.api.model.application.ApplicationDTO;
import io.github.linagora.linid.im.api.model.application.ApplicationMapper;
import io.github.linagora.linid.im.api.model.application.ApplicationRecord;
import io.github.linagora.linid.im.api.model.application.ApplicationViewDTO;
import io.github.linagora.linid.im.api.model.common.AvatarEntity;
import io.github.linagora.linid.im.api.model.manager.ManagerDTO;
import io.github.linagora.linid.im.api.model.manager.ManagerMapper;
import io.github.linagora.linid.im.api.model.manager.ManagerRecord;
import io.github.linagora.linid.im.api.model.manager.ManagerViewDTO;
import io.github.linagora.linid.im.api.model.sync.RecomputeRightsDTO;
import io.github.linagora.linid.im.api.model.sync.RecomputeStatusDTO;
import io.github.linagora.linid.im.api.model.user.UserPrincipal;
import io.github.linagora.linid.im.api.persistence.model.ApplicationAccountRightViewQueryFilterDto;
import io.github.linagora.linid.im.api.persistence.model.ApplicationViewQueryFilterDto;
import io.github.linagora.linid.im.api.persistence.model.ManagedResourceTypeEnum;
import io.github.linagora.linid.im.api.persistence.model.ManagerViewQueryFilterDto;
import io.github.linagora.linid.im.api.service.ApplicationService;
import io.github.linagora.linid.im.api.service.AvatarService;
import io.github.linagora.linid.im.api.service.ComputedRightService;
import io.github.linagora.linid.im.api.service.ManagerService;
import io.github.linagora.linid.im.api.service.OpaApplicationDeployerService;
import io.github.linagora.linid.im.api.service.SyncApiService;
import io.github.linagora.linid.im.corelib.exception.ApiException;
import io.github.linagora.linid.im.corelib.i18n.I18nMessage;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.Parameter;
import io.swagger.v3.oas.annotations.media.Content;
import io.swagger.v3.oas.annotations.media.Schema;
import io.swagger.v3.oas.annotations.responses.ApiResponse;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;

import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/**
 * REST controller for application management endpoints.
 *
 * <p>Provides CRUD operations for applications with pagination and filtering
 * support via {@code spring-query-filter}.</p>
 */
@Slf4j
@RestController
@RequestMapping("/applications")
@RequiredArgsConstructor
@Tag(name = "Applications", description = "Application management endpoints")
public class ApplicationController {

    /**
     * Service removing the avatar image of a deleted entity.
     */
    private final AvatarService avatarService;

    /**
     * Service handling application business logic.
     */
    private final ApplicationService applicationService;

    /**
     * Mapper for entity-to-DTO conversion.
     */
    private final ApplicationMapper applicationMapper;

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
     * Service for deploying OPA application policies.
     */
    private final OpaApplicationDeployerService opaApplicationDeployerService;

    /**
     * Service calling sync-api, which computes the rights of the accounts.
     */
    private final SyncApiService syncApiService;

    /**
     * Service reading the rights that sync-api computed for the accounts on the applications.
     */
    private final ComputedRightService computedRightService;

    /**
     * Mapper converting the computed rights on an application into DTOs.
     */
    private final ApplicationAccountRightMapper applicationAccountRightMapper;

    /**
     * Creates a new application.
     *
     * @param userPrincipal the authenticated user
     * @param application   the application creation record with validated fields
     * @return the created application with HTTP 201 status
     */
    @PostMapping
    @Operation(summary = "Create a new application")
    @ApiResponse(responseCode = "201", description = "Application successfully created")
    @ApiResponse(responseCode = "400", description = "Invalid request body", content = @Content)
    @ApiResponse(responseCode = "403", description = "Caller not allowed to create an application", content = @Content)
    public ResponseEntity<ApplicationDTO> create(
        @AuthenticationPrincipal final UserPrincipal userPrincipal,
        @Valid @RequestBody final ApplicationRecord application) {
        log.info("[{}] Received POST request to create application with {}", userPrincipal.getEmail(),
            application);
        var entity = applicationService.create(userPrincipal, application);
        return ResponseEntity.status(HttpStatus.CREATED).body(applicationMapper.toDTO(entity));
    }

    /**
     * Retrieves a paginated and optionally filtered list of applications.
     *
     * @param userPrincipal the authenticated user
     * @param filters       generated filter DTO from query parameters
     * @param pageable      pagination parameters
     * @return a page of application view DTOs
     */
    @GetMapping
    @Operation(summary = "Get all applications with pagination and filtering")
    @ApiResponse(responseCode = "200", description = "Full list of applications")
    @ApiResponse(responseCode = "206", description = "Partial list of applications (more pages available)")
    public ResponseEntity<Page<ApplicationViewDTO>> findAll(
        @AuthenticationPrincipal final UserPrincipal userPrincipal,
        final ApplicationViewQueryFilterDto filters,
        final Pageable pageable) {
        log.info("[{}] Received GET request to list applications with filters {} and pageable {}",
            userPrincipal.getEmail(), filters, pageable);
        var page = applicationService.findAll(userPrincipal, filters, pageable).map(applicationMapper::toDTO);
        return pagedResponseStatusResolver.resolve(page);
    }

    /**
     * Retrieves an application by its unique identifier.
     *
     * @param userPrincipal the authenticated user
     * @param id            the application UUID
     * @return the application view DTO
     */
    @GetMapping("/{id}")
    @Operation(summary = "Get an application by ID")
    @ApiResponse(responseCode = "200", description = "Application found")
    @ApiResponse(responseCode = "404", description = "Application not found", content = @Content)
    public ResponseEntity<ApplicationViewDTO> findById(
        @AuthenticationPrincipal final UserPrincipal userPrincipal,
        @PathVariable final UUID id) {
        log.info("[{}] Received GET request for application {}", userPrincipal.getEmail(), id);
        var entity = applicationService.findViewById(userPrincipal, id);
        return ResponseEntity.ok(applicationMapper.toDTO(entity));
    }

    /**
     * Updates an application.
     *
     * @param userPrincipal the authenticated user
     * @param id            the application UUID
     * @param application   the update record with validated fields
     * @return the updated application
     */
    @PutMapping("/{id}")
    @Operation(summary = "Update an application")
    @ApiResponse(responseCode = "200", description = "Application successfully updated")
    @ApiResponse(responseCode = "400", description = "Invalid request body", content = @Content)
    @ApiResponse(responseCode = "403", description = "Caller not allowed to change this application",
        content = @Content)
    @ApiResponse(responseCode = "404", description = "Application not found", content = @Content)
    public ResponseEntity<ApplicationDTO> update(
        @AuthenticationPrincipal final UserPrincipal userPrincipal,
        @PathVariable final UUID id,
        @Valid @RequestBody final ApplicationRecord application) {
        log.info("[{}] Received PUT request to update application {} with {}",
            userPrincipal.getEmail(), id, application);
        var entity = applicationService.update(userPrincipal, id, application);
        return ResponseEntity.ok(applicationMapper.toDTO(entity));
    }

    /**
     * Deletes an application by its unique identifier.
     *
     * @param userPrincipal the authenticated user
     * @param id            the application UUID
     * @return HTTP 204 No Content
     */
    @DeleteMapping("/{id}")
    @Operation(summary = "Delete an application by ID")
    @ApiResponse(responseCode = "204", description = "Application successfully deleted")
    @ApiResponse(responseCode = "403", description = "Caller not allowed to delete this application",
        content = @Content)
    @ApiResponse(responseCode = "404", description = "Application not found", content = @Content)
    public ResponseEntity<Void> deleteById(
        @AuthenticationPrincipal final UserPrincipal userPrincipal,
        @PathVariable final UUID id) {
        log.info("[{}] Received DELETE request for application {}", userPrincipal.getEmail(), id);
        applicationService.deleteById(userPrincipal, id);
        avatarService.deleteQuietly(AvatarEntity.APPLICATIONS, id);
        return ResponseEntity.noContent().build();
    }

    /**
     * Triggers deployment of an application's OPA policy script.
     *
     * @param userPrincipal the authenticated user
     * @param id            the application UUID
     * @param force         whether to bypass the pending deployment guard (default: false)
     * @return the updated application with HTTP 201 status
     */
    @PostMapping("/{id}/deploy")
    @Operation(summary = "Trigger deployment of an application's OPA policy")
    @ApiResponse(responseCode = "201", description = "Application deployment triggered/updated")
    @ApiResponse(responseCode = "403", description = "Caller not allowed to deploy this application",
        content = @Content)
    @ApiResponse(responseCode = "404", description = "Application not found", content = @Content)
    public ResponseEntity<ApplicationDTO> deploy(
            @AuthenticationPrincipal final UserPrincipal userPrincipal,
            @PathVariable final UUID id,
            @RequestParam(name = "force", defaultValue = "false")
            @Schema(
                    defaultValue = "false",
                    description = "Force the deployment even if the application is already deployed."
            )
            final boolean force) {
        log.info("[{}] Received POST request to deploy application {} with force={}", userPrincipal.getEmail(), id,
                force);
        // Checked in its own transaction, before the publication: a caller who can read the application but not change
        // it publishes nothing, and the lock is not held while OPA answers.
        applicationService.ensureChangeable(userPrincipal, id);
        var application = opaApplicationDeployerService.deploy(userPrincipal, id, force);
        return ResponseEntity.status(HttpStatus.OK).body(applicationMapper.toDTO(application));
    }

    /**
     * Tells whether a recomputation of the rights of all the accounts on an application runs or waits to run, so that
     * the caller who started one can wait for its end.
     *
     * @param userPrincipal the authenticated user
     * @param id            the application UUID
     * @return the status of the recomputation
     */
    @GetMapping("/{id}/recompute-rights")
    @Operation(summary = "Get the status of the recomputation of the rights of all the accounts on an application")
    @ApiResponse(responseCode = "200", description = "Status of the recomputation")
    @ApiResponse(responseCode = "404", description = "Application not found", content = @Content)
    @ApiResponse(responseCode = "502", description = "Error answered by sync-api", content = @Content)
    @ApiResponse(responseCode = "503", description = "sync-api unreachable", content = @Content)
    public ResponseEntity<RecomputeStatusDTO> getRecomputeStatus(
        @AuthenticationPrincipal final UserPrincipal userPrincipal,
        @PathVariable final UUID id) {
        // Debug only: a waiting recompute button requests this status every few seconds
        log.debug("[{}] Received GET request for the status of the recomputation of application {}",
            userPrincipal.getEmail(), id);
        applicationService.existsById(userPrincipal, id);
        return ResponseEntity.ok(syncApiService.getApplicationRecomputeStatus(id));
    }

    /**
     * Starts the immediate recomputation of the rights of all the accounts on an application, relayed to sync-api,
     * which rebuilds the payloads of all the accounts then computes the rights on the application of the accounts whose
     * pair changed, in the background.
     *
     * <p>Only a caller who can change the application starts it. The application must have a script and a non-null
     * {@code deployedAt}: sync-api would otherwise find no pair to compute.</p>
     *
     * @param userPrincipal the authenticated user
     * @param id            the application UUID
     * @return the answer of sync-api, telling whether a recomputation of the application was already running, with HTTP
     *     202 status
     */
    @PostMapping("/{id}/recompute-rights")
    @Operation(summary = "Recompute the rights of all the accounts on an application")
    @ApiResponse(responseCode = "202", description = "Recomputation started, or already running for this application")
    @ApiResponse(responseCode = "400", description = "Application without script or not deployed", content = @Content)
    @ApiResponse(responseCode = "403", description = "Caller not allowed to change this application",
        content = @Content)
    @ApiResponse(responseCode = "404", description = "Application not found", content = @Content)
    @ApiResponse(responseCode = "502", description = "Error answered by sync-api", content = @Content)
    @ApiResponse(responseCode = "503", description = "sync-api unreachable, or too many recomputations already waiting",
        content = @Content)
    public ResponseEntity<RecomputeRightsDTO> recomputeRights(
        @AuthenticationPrincipal final UserPrincipal userPrincipal,
        @PathVariable final UUID id) {
        log.info("[{}] Received POST request to recompute the rights of application {}", userPrincipal.getEmail(), id);
        applicationService.ensureChangeable(userPrincipal, id);
        var entity = applicationService.findViewById(userPrincipal, id);

        if (!entity.getHasScript() || entity.getDeployedAt() == null) {
            throw new ApiException(
                HttpStatus.BAD_REQUEST.value(),
                I18nMessage.of("error.application.not_deployed", Map.of("id", id.toString()))
            );
        }

        return ResponseEntity.accepted().body(syncApiService.recomputeApplicationRights(id));
    }

    /**
     * Exports the application policy script as an OPA Rego file.
     *
     * @param userPrincipal the authenticated user
     * @param id            the application UUID
     * @return the application Rego script as a downloadable file
     */
    @GetMapping("/{id}/script")
    @Operation(summary = "Export application policy script")
    @ApiResponse(
        responseCode = "200",
        description = "Application Rego script exported successfully",
        content = @Content(
            mediaType = "text/plain"
        )
    )
    @ApiResponse(
        responseCode = "404",
        description = "Application or script not found",
        content = @Content
    )
    public ResponseEntity<byte[]> exportScript(
        @AuthenticationPrincipal final UserPrincipal userPrincipal,
        @PathVariable final UUID id) {
        log.info("[{}] Received GET request to export rego script of application {}", userPrincipal.getEmail(), id);
        var entity = applicationService.findViewById(userPrincipal, id);

        if (entity.getScript() == null || entity.getScript().isBlank()) {
            throw new ApiException(
                HttpStatus.NOT_FOUND.value(),
                I18nMessage.of("error.application.script.not_found", Map.of("id", id.toString()))
            );
        }

        return ResponseEntity.ok()
            .header(
                HttpHeaders.CONTENT_DISPOSITION,
                "attachment; filename=\"" + entity.getCode() + ".rego\""
            )
            .contentType(MediaType.TEXT_PLAIN)
            .body(entity.getScript().getBytes(StandardCharsets.UTF_8));
    }

    /**
     * Retrieves a paginated and optionally filtered list of the managers of the given application.
     *
     * <p>The path variable must stay named {@code applicationId}: Spring also binds the path variables to the
     * filter DTO, and {@code id} would filter on the identifier of the manager record.</p>
     *
     * @param userPrincipal the authenticated user
     * @param applicationId the managed application UUID
     * @param filters       generated filter DTO from query parameters
     * @param pageable      pagination parameters
     * @return a page of application manager view DTOs
     */
    @GetMapping("/{applicationId}/managers")
    @Operation(summary = "Get all managers of an application with pagination and filtering")
    @ApiResponse(responseCode = "200", description = "Full list of application managers")
    @ApiResponse(responseCode = "206", description = "Partial list of application managers (more pages available)")
    @ApiResponse(responseCode = "404", description = "Application not found", content = @Content)
    public ResponseEntity<Page<ManagerViewDTO>> findAllManagers(
        @AuthenticationPrincipal final UserPrincipal userPrincipal,
        @PathVariable final UUID applicationId,
        final ManagerViewQueryFilterDto filters,
        final Pageable pageable) {
        log.info("[{}] Received GET request to list managers of application {} with filters {} and pageable {}",
            userPrincipal.getEmail(), applicationId, filters, pageable);

        var page = managerService
            .findAll(userPrincipal, ManagedResourceTypeEnum.APPLICATION, applicationId, filters, pageable)
            .map(managerMapper::toDTO);
        return pagedResponseStatusResolver.resolve(page);
    }

    /**
     * Adds a manager to the given application.
     *
     * @param userPrincipal the authenticated user
     * @param applicationId the managed application UUID
     * @param record        the payload holding the identifier of the account to add as a manager
     * @return the created manager with HTTP 201 status
     */
    @PostMapping("/{applicationId}/managers")
    @Operation(summary = "Add a manager to an application")
    @ApiResponse(responseCode = "201", description = "Manager successfully added")
    @ApiResponse(responseCode = "400", description = "Invalid request body or account already manager",
        content = @Content)
    @ApiResponse(responseCode = "403", description = "Caller not allowed to name this manager", content = @Content)
    @ApiResponse(responseCode = "404", description = "Application or account not found", content = @Content)
    public ResponseEntity<ManagerDTO> addManager(
        @AuthenticationPrincipal final UserPrincipal userPrincipal,
        @PathVariable final UUID applicationId,
        @Valid @RequestBody final ManagerRecord record) {
        log.info("[{}] Received POST request to add a manager to application {} with {}",
            userPrincipal.getEmail(), applicationId, record);
        var entity = managerService.add(userPrincipal, ManagedResourceTypeEnum.APPLICATION, applicationId, record);
        return ResponseEntity.status(HttpStatus.CREATED).body(managerMapper.toDTO(entity));
    }

    /**
     * Removes a manager from the given application.
     *
     * @param userPrincipal the authenticated user
     * @param applicationId the managed application UUID
     * @param accountId     the manager account UUID
     * @return HTTP 204 No Content
     */
    @DeleteMapping("/{applicationId}/managers/{accountId}")
    @Operation(summary = "Remove a manager from an application")
    @ApiResponse(responseCode = "204", description = "Manager successfully removed")
    @ApiResponse(responseCode = "403", description = "Caller not allowed to remove this manager", content = @Content)
    @ApiResponse(responseCode = "404", description = "Application or manager not found", content = @Content)
    public ResponseEntity<Void> removeManager(
        @AuthenticationPrincipal final UserPrincipal userPrincipal,
        @PathVariable final UUID applicationId,
        @PathVariable final UUID accountId) {
        log.info("[{}] Received DELETE request to remove manager {} from application {}",
            userPrincipal.getEmail(), accountId, applicationId);
        managerService.remove(userPrincipal, ManagedResourceTypeEnum.APPLICATION, applicationId, accountId);
        return ResponseEntity.noContent().build();
    }

    /**
     * Retrieves the accounts with computed rights on an application, with these rights but without the claims.
     *
     * @param userPrincipal the authenticated user
     * @param applicationId the application UUID
     * @param filters       generated filter DTO from query parameters
     * @param role          application roles, an account holding any of them matching
     * @param search        text to find in the external identifier, first name, last name or email
     * @param pageable      pagination parameters
     * @return a page of the accounts with computed rights on the application
     */
    @GetMapping("/{applicationId}/accounts")
    @Operation(summary = "Get the accounts with computed rights on an application, with pagination and filtering",
        description = "Lists, for the application given in the path, the accounts sync-api computed rights for, "
            + "with their identity and status: access, application roles, date of the computation and whether it is "
            + "outdated, never the claims. Read by the SUPER_ADMIN, the applications "
            + "administrators and auditors and the managers of the application, who see the identity of the accounts "
            + "even when they cannot read them. Filters: allow, status, outdated, role and search. Sorts on lastname "
            + "(default), firstname, externalId, email, allow or computedAt, then by last name, first name, email "
            + "and identifier.")
    @ApiResponse(responseCode = "200",
        description = "Full list of the accounts with computed rights on the application")
    @ApiResponse(responseCode = "206",
        description = "Partial list of the accounts with computed rights on the application (more pages available)")
    @ApiResponse(responseCode = "404",
        description = "Application not found, or caller not allowed to read the computed rights on it",
        content = @Content)
    public ResponseEntity<Page<ApplicationAccountRightDTO>> findAllAccounts(
        @AuthenticationPrincipal final UserPrincipal userPrincipal,
        @PathVariable final UUID applicationId,
        final ApplicationAccountRightViewQueryFilterDto filters,
        @Parameter(description = "Application role: only the accounts holding it; repeat the parameter to keep the "
            + "accounts holding any of the roles. Blank values are ignored")
        @RequestParam(required = false) final List<String> role,
        @Parameter(description = "Text to find in the external identifier, first name, last name or email, case "
            + "ignored and matched literally (% and _ are not wildcards). Ignored when blank")
        @RequestParam(required = false) final String search,
        final Pageable pageable) {
        log.info("[{}] Received GET request for application {} accounts with filters {}, roles {}, search {} and "
            + "pageable {}", userPrincipal.getEmail(), applicationId, filters, role, search, pageable);
        var page = computedRightService.findAllByApplicationId(userPrincipal, applicationId, filters, role, search,
                pageable)
            .map(applicationAccountRightMapper::toDTO);
        return pagedResponseStatusResolver.resolve(page);
    }
}
