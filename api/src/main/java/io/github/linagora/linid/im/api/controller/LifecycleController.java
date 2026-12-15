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
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * REST controller for the lifecycle of the accounts and of the organizational units.
 *
 * <p>Each request targets exactly one account ({@code accountId}) or one organizational unit
 * ({@code organizationalUnitId}) in its body. An account can be suspended, deactivated, reactivated and
 * activated, and its validity period start can be scheduled; an organizational unit can only be suspended
 * and reactivated. Each endpoint answers the updated lifecycle: the computed status is read on the
 * account or on the organizational unit.</p>
 */
@Slf4j
@RestController
@RequestMapping("/lifecycles")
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
     * Suspends an account or an organizational unit (immediate or scheduled suspension).
     *
     * @param userPrincipal the authenticated user
     * @param record        the suspension request (target, suspension period and reason fields)
     * @return the updated lifecycle
     */
    @PutMapping("/suspend")
    @Operation(summary = "Suspend an account or an organizational unit (immediate or scheduled)")
    @ApiResponse(responseCode = "200", description = "Account or organizational unit successfully suspended")
    @ApiResponse(responseCode = "400", description = "Invalid request body", content = @Content)
    @ApiResponse(responseCode = "403", description = "Caller not allowed to change this account or organizational unit",
        content = @Content)
    @ApiResponse(responseCode = "404", description = "Account or organizational unit not found", content = @Content)
    public ResponseEntity<LifecycleDTO> suspend(
        @AuthenticationPrincipal final UserPrincipal userPrincipal,
        @Valid @RequestBody final LifecycleSuspensionRecord record) {
        log.info("[{}] Received PUT request to suspend with {}", userPrincipal.getEmail(), record);
        return ResponseEntity.ok(lifecycleMapper.toDTO(lifecycleService.suspend(userPrincipal, record)));
    }

    /**
     * Reactivates an account or an organizational unit (lifts its suspension, or re-validates a
     * deactivated account).
     *
     * @param userPrincipal the authenticated user
     * @param record        the reactivation request (target, mandatory justification comment)
     * @return the updated lifecycle
     */
    @PutMapping("/reactivate")
    @Operation(summary = "Reactivate an account or an organizational unit")
    @ApiResponse(responseCode = "200", description = "Account or organizational unit successfully reactivated")
    @ApiResponse(responseCode = "400", description = "Invalid request body", content = @Content)
    @ApiResponse(responseCode = "403", description = "Caller not allowed to change this account or organizational unit",
        content = @Content)
    @ApiResponse(responseCode = "404", description = "Account or organizational unit not found", content = @Content)
    public ResponseEntity<LifecycleDTO> reactivate(
        @AuthenticationPrincipal final UserPrincipal userPrincipal,
        @Valid @RequestBody final LifecycleReactivationRecord record) {
        log.info("[{}] Received PUT request to reactivate with {}", userPrincipal.getEmail(), record);
        return ResponseEntity.ok(lifecycleMapper.toDTO(lifecycleService.reactivate(userPrincipal, record)));
    }

    /**
     * Deactivates an account (immediate or scheduled deactivation, sets its validity period end).
     *
     * @param userPrincipal the authenticated user
     * @param record        the deactivation request (target, deactivation timestamp and reason fields)
     * @return the updated lifecycle
     */
    @PutMapping("/deactivate")
    @Operation(summary = "Deactivate an account (immediate or scheduled)")
    @ApiResponse(responseCode = "200", description = "Account successfully deactivated")
    @ApiResponse(responseCode = "400", description = "Invalid request body, or organizational unit targeted",
        content = @Content)
    @ApiResponse(responseCode = "403", description = "Caller not allowed to change this account", content = @Content)
    @ApiResponse(responseCode = "404", description = "Account not found", content = @Content)
    public ResponseEntity<LifecycleDTO> deactivate(
        @AuthenticationPrincipal final UserPrincipal userPrincipal,
        @Valid @RequestBody final LifecycleDeactivationRecord record) {
        log.info("[{}] Received PUT request to deactivate with {}", userPrincipal.getEmail(), record);
        return ResponseEntity.ok(lifecycleMapper.toDTO(lifecycleService.deactivate(userPrincipal, record)));
    }

    /**
     * Activates an account once business rules are satisfied.
     *
     * @param userPrincipal the authenticated user
     * @param record        the activation request (target, new {@code activationAt})
     * @return the updated lifecycle
     */
    @PutMapping("/activate")
    @Operation(summary = "Activate an account when business rules are met")
    @ApiResponse(responseCode = "200", description = "Account successfully activated")
    @ApiResponse(responseCode = "400", description = "Activation rules violated, or organizational unit targeted",
        content = @Content)
    @ApiResponse(responseCode = "403", description = "Caller not allowed to change this account", content = @Content)
    @ApiResponse(responseCode = "404", description = "Account or account lifecycle not found", content = @Content)
    public ResponseEntity<LifecycleDTO> activate(
        @AuthenticationPrincipal final UserPrincipal userPrincipal,
        @Valid @RequestBody final LifecycleActivationRecord record) {
        log.info("[{}] Received PUT request to activate with {}", userPrincipal.getEmail(), record);
        return ResponseEntity.ok(lifecycleMapper.toDTO(lifecycleService.activate(userPrincipal, record)));
    }

    /**
     * Schedules the validity period start of an account (administrative action, distinct from the
     * {@code activationAt} timestamp set by {@code /lifecycles/activate}).
     *
     * @param userPrincipal the authenticated user
     * @param record        the validity request (target, validity period start)
     * @return the updated lifecycle
     */
    @PutMapping("/schedule-activation")
    @Operation(summary = "Schedule the validity period start of an account")
    @ApiResponse(responseCode = "200", description = "Validity successfully updated")
    @ApiResponse(responseCode = "400", description = "Invalid request body, or organizational unit targeted",
        content = @Content)
    @ApiResponse(responseCode = "403", description = "Caller not allowed to change this account", content = @Content)
    @ApiResponse(responseCode = "404", description = "Account not found", content = @Content)
    public ResponseEntity<LifecycleDTO> scheduleActivation(
        @AuthenticationPrincipal final UserPrincipal userPrincipal,
        @Valid @RequestBody final LifecycleValidityRecord record) {
        log.info("[{}] Received PUT request to schedule activation with {}", userPrincipal.getEmail(), record);
        return ResponseEntity.ok(lifecycleMapper.toDTO(lifecycleService.scheduleActivation(userPrincipal, record)));
    }
}
