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

import io.github.linagora.linid.im.api.model.lifecycle.LifecycleActivationRecord;
import io.github.linagora.linid.im.api.model.lifecycle.LifecycleDeactivationRecord;
import io.github.linagora.linid.im.api.model.lifecycle.LifecycleReactivationRecord;
import io.github.linagora.linid.im.api.model.lifecycle.LifecycleSuspensionRecord;
import io.github.linagora.linid.im.api.model.lifecycle.LifecycleValidityRecord;
import io.github.linagora.linid.im.api.model.user.UserPrincipal;
import io.github.linagora.linid.im.api.persistence.model.Lifecycle;

/**
 * Service changing the lifecycle of the accounts and of the organizational units.
 *
 * <p>Each request targets exactly one account or one organizational unit. An account can be suspended,
 * deactivated, reactivated and activated, and its validity period start can be scheduled; an
 * organizational unit can only be suspended and reactivated.</p>
 */
public interface LifecycleService {

    /**
     * Suspends an account or an organizational unit, either immediately or as a scheduled suspension,
     * after enforcing the business rules delegated to {@code AccountSuspensionValidator} or
     * {@code OrganizationalUnitSuspensionValidator}.
     *
     * @param userPrincipal the authenticated user
     * @param record        the suspension request (target, suspension period and reason fields)
     * @return the updated lifecycle
     */
    Lifecycle suspend(UserPrincipal userPrincipal, LifecycleSuspensionRecord record);

    /**
     * Reactivates an account or an organizational unit (lifts its suspension, or re-validates a
     * deactivated account), after enforcing the business rules delegated to
     * {@code AccountReactivationValidator} or {@code OrganizationalUnitReactivationValidator}.
     *
     * @param userPrincipal the authenticated user
     * @param record        the reactivation request (target, mandatory justification comment)
     * @return the updated lifecycle
     */
    Lifecycle reactivate(UserPrincipal userPrincipal, LifecycleReactivationRecord record);

    /**
     * Deactivates an account (sets its validity period end), either immediately or as a scheduled
     * deactivation, after enforcing the business rules delegated to {@code AccountDeactivationValidator}.
     *
     * @param userPrincipal the authenticated user
     * @param record        the deactivation request (target, deactivation timestamp and reason fields)
     * @return the updated lifecycle
     */
    Lifecycle deactivate(UserPrincipal userPrincipal, LifecycleDeactivationRecord record);

    /**
     * Sets the {@code activationAt} timestamp of an account, after enforcing the business rules delegated
     * to {@code AccountActivationValidator}.
     *
     * @param userPrincipal the authenticated user
     * @param record        the activation request (target, new {@code activationAt})
     * @return the updated lifecycle
     */
    Lifecycle activate(UserPrincipal userPrincipal, LifecycleActivationRecord record);

    /**
     * Schedules the validity period start of an account, after enforcing the business rules delegated to
     * {@code AccountValidityValidator}. The existing validity period end is preserved. This is distinct
     * from {@link #activate} which records the {@code activationAt} timestamp.
     *
     * @param userPrincipal the authenticated user
     * @param record        the validity request (target, validity period start)
     * @return the updated lifecycle
     */
    Lifecycle scheduleActivation(UserPrincipal userPrincipal, LifecycleValidityRecord record);
}
