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

import io.github.linagora.linid.im.api.model.lifecycle.LifecycleActivationRecord;
import io.github.linagora.linid.im.api.model.lifecycle.LifecycleDTO;
import io.github.linagora.linid.im.api.model.lifecycle.LifecycleDeactivationRecord;
import io.github.linagora.linid.im.api.model.lifecycle.LifecycleMapper;
import io.github.linagora.linid.im.api.model.lifecycle.LifecycleReactivationRecord;
import io.github.linagora.linid.im.api.model.lifecycle.LifecycleSuspensionRecord;
import io.github.linagora.linid.im.api.model.lifecycle.LifecycleValidityRecord;
import io.github.linagora.linid.im.api.model.user.UserPrincipal;
import io.github.linagora.linid.im.api.service.LifecycleService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.media.Content;
import io.swagger.v3.oas.annotations.responses.ApiResponse;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RestController;

/**
 * REST controller for the lifecycle of the accounts and of the organizational units.
 *
 * <p>An account can be suspended, deactivated, reactivated and activated, and its validity period start
 * can be scheduled, through {@code /accounts/{id}/lifecycle}; an organizational unit can only be suspended
 * and reactivated, through {@code /organizational-units/{id}/lifecycle}. Each endpoint answers the updated
 * lifecycle: the computed status is read on the account or on the organizational unit.</p>
 */
@Slf4j
@RestController
@RequiredArgsConstructor
@Tag(name = "Lifecycles", description = "Lifecycle of the accounts and of the organizational units")
public class LifecycleController {

    /**
     * Service handling the lifecycle business logic.
     */
    private final LifecycleService lifecycleService;

    /**
     * Mapper for entity-to-DTO conversion.
     */
    private final LifecycleMapper lifecycleMapper;

    /**
     * Suspends an account (immediate or scheduled suspension).
     *
     * @param userPrincipal the authenticated user
     * @param id            the account UUID
     * @param record        the suspension request (suspension period and reason fields)
     * @return the updated lifecycle
     */
    @PutMapping("/accounts/{id}/lifecycle/suspend")
    @Operation(summary = "Suspend an account (immediate or scheduled)")
    @ApiResponse(responseCode = "200", description = "Account successfully suspended")
    @ApiResponse(responseCode = "400", description = "Invalid request body", content = @Content)
    @ApiResponse(responseCode = "403", description = "Caller not allowed to change this account", content = @Content)
    @ApiResponse(responseCode = "404", description = "Account not found", content = @Content)
    public ResponseEntity<LifecycleDTO> suspendAccount(
        @AuthenticationPrincipal final UserPrincipal userPrincipal,
        @PathVariable final UUID id,
        @Valid @RequestBody final LifecycleSuspensionRecord record) {
        log.info("[{}] Received PUT request for account {} to suspend with {}", userPrincipal.getEmail(), id, record);
        return ResponseEntity.ok(lifecycleMapper.toDTO(lifecycleService.suspendAccount(userPrincipal, id, record)));
    }

    /**
     * Reactivates an account (lifts its suspension, or re-validates it when deactivated).
     *
     * @param userPrincipal the authenticated user
     * @param id            the account UUID
     * @param record        the reactivation request (mandatory justification comment, optional validity end)
     * @return the updated lifecycle
     */
    @PutMapping("/accounts/{id}/lifecycle/reactivate")
    @Operation(summary = "Reactivate an account")
    @ApiResponse(responseCode = "200", description = "Account successfully reactivated")
    @ApiResponse(responseCode = "400", description = "Invalid request body", content = @Content)
    @ApiResponse(responseCode = "403", description = "Caller not allowed to change this account", content = @Content)
    @ApiResponse(responseCode = "404", description = "Account not found", content = @Content)
    public ResponseEntity<LifecycleDTO> reactivateAccount(
        @AuthenticationPrincipal final UserPrincipal userPrincipal,
        @PathVariable final UUID id,
        @Valid @RequestBody final LifecycleReactivationRecord record) {
        log.info("[{}] Received PUT request for account {} to reactivate with {}",
            userPrincipal.getEmail(), id, record);
        return ResponseEntity.ok(lifecycleMapper.toDTO(lifecycleService.reactivateAccount(userPrincipal, id, record)));
    }

    /**
     * Deactivates an account (immediate or scheduled deactivation, sets its validity period end).
     *
     * @param userPrincipal the authenticated user
     * @param id            the account UUID
     * @param record        the deactivation request (deactivation timestamp and reason fields)
     * @return the updated lifecycle
     */
    @PutMapping("/accounts/{id}/lifecycle/deactivate")
    @Operation(summary = "Deactivate an account (immediate or scheduled)")
    @ApiResponse(responseCode = "200", description = "Account successfully deactivated")
    @ApiResponse(responseCode = "400", description = "Invalid request body", content = @Content)
    @ApiResponse(responseCode = "403", description = "Caller not allowed to change this account", content = @Content)
    @ApiResponse(responseCode = "404", description = "Account not found", content = @Content)
    public ResponseEntity<LifecycleDTO> deactivate(
        @AuthenticationPrincipal final UserPrincipal userPrincipal,
        @PathVariable final UUID id,
        @Valid @RequestBody final LifecycleDeactivationRecord record) {
        log.info("[{}] Received PUT request for account {} to deactivate with {}",
            userPrincipal.getEmail(), id, record);
        return ResponseEntity.ok(lifecycleMapper.toDTO(lifecycleService.deactivate(userPrincipal, id, record)));
    }

    /**
     * Activates an account once business rules are satisfied.
     *
     * @param userPrincipal the authenticated user
     * @param id            the account UUID
     * @param record        the activation request (new {@code activationAt})
     * @return the updated lifecycle
     */
    @PutMapping("/accounts/{id}/lifecycle/activate")
    @Operation(summary = "Activate an account when business rules are met")
    @ApiResponse(responseCode = "200", description = "Account successfully activated")
    @ApiResponse(responseCode = "400", description = "Activation rules violated", content = @Content)
    @ApiResponse(responseCode = "403", description = "Caller not allowed to change this account", content = @Content)
    @ApiResponse(responseCode = "404", description = "Account or account lifecycle not found", content = @Content)
    public ResponseEntity<LifecycleDTO> activate(
        @AuthenticationPrincipal final UserPrincipal userPrincipal,
        @PathVariable final UUID id,
        @Valid @RequestBody final LifecycleActivationRecord record) {
        log.info("[{}] Received PUT request for account {} to activate with {}", userPrincipal.getEmail(), id, record);
        return ResponseEntity.ok(lifecycleMapper.toDTO(lifecycleService.activate(userPrincipal, id, record)));
    }

    /**
     * Schedules the validity period start of an account (administrative action, distinct from the
     * {@code activationAt} timestamp set by {@code /accounts/{id}/lifecycle/activate}).
     *
     * @param userPrincipal the authenticated user
     * @param id            the account UUID
     * @param record        the validity request (validity period start)
     * @return the updated lifecycle
     */
    @PutMapping("/accounts/{id}/lifecycle/schedule-activation")
    @Operation(summary = "Schedule the validity period start of an account")
    @ApiResponse(responseCode = "200", description = "Validity successfully updated")
    @ApiResponse(responseCode = "400", description = "Invalid request body", content = @Content)
    @ApiResponse(responseCode = "403", description = "Caller not allowed to change this account", content = @Content)
    @ApiResponse(responseCode = "404", description = "Account not found", content = @Content)
    public ResponseEntity<LifecycleDTO> scheduleActivation(
        @AuthenticationPrincipal final UserPrincipal userPrincipal,
        @PathVariable final UUID id,
        @Valid @RequestBody final LifecycleValidityRecord record) {
        log.info("[{}] Received PUT request for account {} to schedule activation with {}",
            userPrincipal.getEmail(), id, record);
        return ResponseEntity.ok(lifecycleMapper.toDTO(lifecycleService.scheduleActivation(userPrincipal, id, record)));
    }

    /**
     * Suspends an organizational unit (immediate or scheduled suspension).
     *
     * @param userPrincipal the authenticated user
     * @param id            the organizational unit UUID
     * @param record        the suspension request (suspension period and reason fields)
     * @return the updated lifecycle
     */
    @PutMapping("/organizational-units/{id}/lifecycle/suspend")
    @Operation(summary = "Suspend an organizational unit (immediate or scheduled)")
    @ApiResponse(responseCode = "200", description = "Organizational unit successfully suspended")
    @ApiResponse(responseCode = "400", description = "Invalid request body", content = @Content)
    @ApiResponse(responseCode = "403", description = "Caller not allowed to change this organizational unit",
        content = @Content)
    @ApiResponse(responseCode = "404", description = "Organizational unit not found", content = @Content)
    public ResponseEntity<LifecycleDTO> suspendOrganizationalUnit(
        @AuthenticationPrincipal final UserPrincipal userPrincipal,
        @PathVariable final UUID id,
        @Valid @RequestBody final LifecycleSuspensionRecord record) {
        log.info("[{}] Received PUT request for organizational unit {} to suspend with {}",
            userPrincipal.getEmail(), id, record);
        var lifecycle = lifecycleService.suspendOrganizationalUnit(userPrincipal, id, record);
        return ResponseEntity.ok(lifecycleMapper.toDTO(lifecycle));
    }

    /**
     * Reactivates an organizational unit (lifts its suspension).
     *
     * @param userPrincipal the authenticated user
     * @param id            the organizational unit UUID
     * @param record        the reactivation request (mandatory justification comment)
     * @return the updated lifecycle
     */
    @PutMapping("/organizational-units/{id}/lifecycle/reactivate")
    @Operation(summary = "Reactivate an organizational unit")
    @ApiResponse(responseCode = "200", description = "Organizational unit successfully reactivated")
    @ApiResponse(responseCode = "400", description = "Invalid request body, or validityEnd given", content = @Content)
    @ApiResponse(responseCode = "403", description = "Caller not allowed to change this organizational unit",
        content = @Content)
    @ApiResponse(responseCode = "404", description = "Organizational unit not found", content = @Content)
    public ResponseEntity<LifecycleDTO> reactivateOrganizationalUnit(
        @AuthenticationPrincipal final UserPrincipal userPrincipal,
        @PathVariable final UUID id,
        @Valid @RequestBody final LifecycleReactivationRecord record) {
        log.info("[{}] Received PUT request for organizational unit {} to reactivate with {}",
            userPrincipal.getEmail(), id, record);
        var lifecycle = lifecycleService.reactivateOrganizationalUnit(userPrincipal, id, record);
        return ResponseEntity.ok(lifecycleMapper.toDTO(lifecycle));
    }
}
