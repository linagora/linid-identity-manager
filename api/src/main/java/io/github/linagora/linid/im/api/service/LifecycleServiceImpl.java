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
import io.github.linagora.linid.im.api.model.lifecycle.LifecycleActivationRecord;
import io.github.linagora.linid.im.api.model.lifecycle.LifecycleDeactivationRecord;
import io.github.linagora.linid.im.api.model.lifecycle.LifecycleMapper;
import io.github.linagora.linid.im.api.model.lifecycle.LifecycleReactivationRecord;
import io.github.linagora.linid.im.api.model.lifecycle.LifecycleSuspensionRecord;
import io.github.linagora.linid.im.api.model.lifecycle.LifecycleTarget;
import io.github.linagora.linid.im.api.model.lifecycle.LifecycleValidityRecord;
import io.github.linagora.linid.im.api.model.user.UserPrincipal;
import io.github.linagora.linid.im.api.persistence.interceptor.RlsInterceptor;
import io.github.linagora.linid.im.api.persistence.model.Lifecycle;
import io.github.linagora.linid.im.api.persistence.repository.AccountRepository;
import io.github.linagora.linid.im.api.persistence.repository.LifecycleRepository;
import io.github.linagora.linid.im.api.persistence.repository.OrganizationalUnitRepository;
import io.github.linagora.linid.im.api.service.validation.AccountActivationValidator;
import io.github.linagora.linid.im.api.service.validation.AccountDeactivationValidator;
import io.github.linagora.linid.im.api.service.validation.AccountReactivationValidator;
import io.github.linagora.linid.im.api.service.validation.AccountSuspensionValidator;
import io.github.linagora.linid.im.api.service.validation.AccountValidityValidator;
import io.github.linagora.linid.im.api.service.validation.LifecycleRequestValidator;
import io.github.linagora.linid.im.api.service.validation.OrganizationalUnitReactivationValidator;
import io.github.linagora.linid.im.api.service.validation.OrganizationalUnitSuspensionValidator;
import io.github.linagora.linid.im.corelib.exception.ApiException;
import io.github.linagora.linid.im.corelib.i18n.I18nMessage;
import java.time.OffsetDateTime;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Implementation of {@link LifecycleService}.
 *
 * <p>Every operation first checks the request: exactly one target, an action that applies to it and,
 * for an account, the fields required for an account. It then checks that the caller reads the target
 * under row-level security, loads its lifecycle, applies the business rules of the action and saves the
 * lifecycle. The update policy of the {@code lifecycles} table refuses the change to a caller who can
 * read the target but not change it.</p>
 */
@Service
@RequiredArgsConstructor
@Transactional
public class LifecycleServiceImpl implements LifecycleService {

    /**
     * Repository for lifecycle persistence operations.
     */
    private final LifecycleRepository lifecycleRepository;

    /**
     * Repository used to check that the targeted account exists and is readable by the caller.
     */
    private final AccountRepository accountRepository;

    /**
     * Repository used to check that the targeted organizational unit exists and is readable by the caller.
     */
    private final OrganizationalUnitRepository organizationalUnitRepository;

    /**
     * Mapper applying the lifecycle requests onto the persisted entity.
     */
    private final LifecycleMapper lifecycleMapper;

    /**
     * Shared mapper converting between API period records and persistence ranges, used to compute the
     * reconstructed periods.
     */
    private final CommonMapper commonMapper;

    /**
     * Validator of the target and of the fields required for an account.
     */
    private final LifecycleRequestValidator lifecycleRequestValidator;

    /**
     * Validator enforcing the business rules of the account suspension flow.
     */
    private final AccountSuspensionValidator accountSuspensionValidator;

    /**
     * Validator enforcing the business rules of the account deactivation flow.
     */
    private final AccountDeactivationValidator accountDeactivationValidator;

    /**
     * Validator enforcing the business rules of the account reactivation flow.
     */
    private final AccountReactivationValidator accountReactivationValidator;

    /**
     * Validator enforcing the business rules of the account activation flow.
     */
    private final AccountActivationValidator accountActivationValidator;

    /**
     * Validator enforcing the business rules of the account validity scheduling flow.
     */
    private final AccountValidityValidator accountValidityValidator;

    /**
     * Validator enforcing the business rules of the organizational unit suspension flow.
     */
    private final OrganizationalUnitSuspensionValidator organizationalUnitSuspensionValidator;

    /**
     * Validator enforcing the business rules of the organizational unit reactivation flow.
     */
    private final OrganizationalUnitReactivationValidator organizationalUnitReactivationValidator;

    /**
     * Interceptor setting the RLS context of the calling user for the current transaction.
     */
    private final RlsInterceptor rlsInterceptor;

    @Override
    public Lifecycle suspend(final UserPrincipal userPrincipal, final LifecycleSuspensionRecord record) {
        rlsInterceptor.securize(userPrincipal);

        lifecycleRequestValidator.ensureSingleTarget(record);
        Lifecycle lifecycle = load(record);

        if (record.accountId() != null) {
            accountSuspensionValidator.validate(lifecycle, record, record.accountId());
        } else {
            organizationalUnitSuspensionValidator.validate(lifecycle, record, record.organizationalUnitId());
        }

        lifecycleMapper.applySuspension(lifecycle, record, userPrincipal.getId());
        return lifecycleRepository.saveAndFlush(lifecycle);
    }

    @Override
    public Lifecycle reactivate(final UserPrincipal userPrincipal, final LifecycleReactivationRecord record) {
        rlsInterceptor.securize(userPrincipal);

        lifecycleRequestValidator.ensureSingleTarget(record);
        lifecycleRequestValidator.ensureAbsentForOrganizationalUnit(record, record.validityEnd(), "validityEnd");
        Lifecycle lifecycle = load(record);

        if (record.accountId() != null) {
            accountReactivationValidator.validate(lifecycle, record, record.accountId());
        } else {
            organizationalUnitReactivationValidator.validate(lifecycle, record, record.organizationalUnitId());
        }

        // Lift an existing suspension: a scheduled (not-yet-started) one is cancelled outright, since
        // ending it at now would produce an invalid range; an already-started one is simply ended now.
        // Its reason fields are cleared.
        if (lifecycle.getSuspensionPeriod() != null) {
            OffsetDateTime now = OffsetDateTime.now();
            OffsetDateTime suspensionStart = commonMapper.startOf(lifecycle.getSuspensionPeriod());
            if (suspensionStart != null && suspensionStart.isAfter(now)) {
                lifecycle.setSuspensionPeriod(null);
            } else {
                lifecycle.setSuspensionPeriod(commonMapper.toRange(new PeriodRecord(suspensionStart, now)));
            }
            lifecycle.setSuspensionReason(null);
            lifecycle.setSuspensionSubreason(null);
            lifecycle.setSuspensionComment(null);
        }

        // Re-validate a deactivated account: push the validity period end to the requested date while
        // preserving the existing start. The deactivation reason fields are intentionally kept.
        if (record.validityEnd() != null) {
            OffsetDateTime validityStart = commonMapper.startOf(lifecycle.getValidityPeriod());
            lifecycle.setValidityPeriod(
                commonMapper.toRange(new PeriodRecord(validityStart, record.validityEnd())));
        }

        lifecycleMapper.applyReactivation(lifecycle, record, userPrincipal.getId());
        return lifecycleRepository.saveAndFlush(lifecycle);
    }

    @Override
    public Lifecycle deactivate(final UserPrincipal userPrincipal, final LifecycleDeactivationRecord record) {
        rlsInterceptor.securize(userPrincipal);

        ensureAccountTarget(record, "deactivate");
        lifecycleRequestValidator.ensureRequired(record, record.deactivationAt(), "deactivationAt");
        lifecycleRequestValidator.ensureRequired(record, record.reason(), "reason");
        lifecycleRequestValidator.ensureRequired(record, record.subreason(), "subreason");
        Lifecycle lifecycle = load(record);

        accountDeactivationValidator.validate(lifecycle, record, record.accountId());

        // The deactivation timestamp becomes the validity period end; the existing start is preserved.
        OffsetDateTime validityStart = commonMapper.startOf(lifecycle.getValidityPeriod());
        lifecycle.setValidityPeriod(
            commonMapper.toRange(new PeriodRecord(validityStart, record.deactivationAt())));
        lifecycleMapper.applyDeactivation(lifecycle, record, userPrincipal.getId());
        return lifecycleRepository.saveAndFlush(lifecycle);
    }

    @Override
    public Lifecycle activate(final UserPrincipal userPrincipal, final LifecycleActivationRecord record) {
        rlsInterceptor.securize(userPrincipal);

        ensureAccountTarget(record, "activate");
        lifecycleRequestValidator.ensureRequired(record, record.activationAt(), "activationAt");
        Lifecycle lifecycle = load(record);

        accountActivationValidator.validate(lifecycle, record, record.accountId());

        lifecycle.setActivationAt(record.activationAt());
        lifecycle.setUpdatedBy(userPrincipal.getId());
        return lifecycleRepository.saveAndFlush(lifecycle);
    }

    @Override
    public Lifecycle scheduleActivation(final UserPrincipal userPrincipal, final LifecycleValidityRecord record) {
        rlsInterceptor.securize(userPrincipal);

        ensureAccountTarget(record, "schedule-activation");
        lifecycleRequestValidator.ensureRequired(record, record.validityStart(), "validityStart");
        Lifecycle lifecycle = load(record);

        accountValidityValidator.validate(lifecycle, record, record.accountId());

        // Only the validity period start is updated; the existing end is preserved.
        OffsetDateTime validityEnd = commonMapper.endOf(lifecycle.getValidityPeriod());
        lifecycle.setValidityPeriod(
            commonMapper.toRange(new PeriodRecord(record.validityStart(), validityEnd)));
        lifecycle.setUpdatedBy(userPrincipal.getId());
        return lifecycleRepository.saveAndFlush(lifecycle);
    }

    /**
     * Ensures the request targets exactly one account, for an action that only applies to an account.
     *
     * @param target the targeted account or organizational unit
     * @param action the name of the action, used in the error message
     * @throws ApiException (HTTP 400) when the request targets no account, or an organizational unit
     */
    private void ensureAccountTarget(final LifecycleTarget target, final String action) {
        lifecycleRequestValidator.ensureSingleTarget(target);
        lifecycleRequestValidator.ensureAccountTarget(target, action);
    }

    /**
     * Loads the lifecycle of the targeted account or organizational unit, after checking that the caller
     * reads the target.
     *
     * @param target the targeted account or organizational unit, exactly one of them being given
     * @return the persisted lifecycle
     * @throws ApiException (HTTP 404) when the target or its lifecycle does not exist, or is hidden from the
     *     caller by row-level security
     */
    private Lifecycle load(final LifecycleTarget target) {
        if (target.accountId() != null) {
            UUID accountId = target.accountId();
            if (!accountRepository.existsById(accountId)) {
                throw notFound("error.account.not_found", accountId);
            }
            return lifecycleRepository.findByAccountId(accountId)
                .orElseThrow(() -> notFound("error.account.status.not_found", accountId));
        }

        UUID organizationalUnitId = target.organizationalUnitId();
        if (!organizationalUnitRepository.existsById(organizationalUnitId)) {
            throw notFound("error.organizational.unit.not_found", organizationalUnitId);
        }
        return lifecycleRepository.findByOrganizationalUnitId(organizationalUnitId)
            .orElseThrow(() -> notFound("error.organizational.unit.status.not_found", organizationalUnitId));
    }

    /**
     * Builds a 404 error about the given identifier.
     *
     * @param key the i18n key of the error
     * @param id  the identifier of the missing resource
     * @return the API exception with HTTP 404 status
     */
    private ApiException notFound(final String key, final UUID id) {
        return new ApiException(HttpStatus.NOT_FOUND.value(), I18nMessage.of(key, Map.of("id", id.toString())));
    }
}
