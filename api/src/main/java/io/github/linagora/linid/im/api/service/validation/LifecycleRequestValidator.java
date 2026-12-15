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

package io.github.linagora.linid.im.api.service.validation;

import io.github.linagora.linid.im.api.model.lifecycle.LifecycleTarget;
import io.github.linagora.linid.im.corelib.exception.ApiException;
import io.github.linagora.linid.im.corelib.i18n.I18nMessage;
import java.util.Map;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;

/**
 * Validates the parts of a {@code /lifecycles} request shared by the accounts and the organizational units.
 *
 * <p>A request targets exactly one account or one organizational unit. The fields that only apply to an
 * account are optional in the payload, shared with the organizational units: they are checked here once
 * the request is known to target an account.</p>
 */
@Component
public class LifecycleRequestValidator {

    /**
     * Rejects a request that targets no account and no organizational unit, or both.
     *
     * @param target the targeted account or organizational unit
     * @throws ApiException with key {@code error.lifecycle.target_invalid} (HTTP 400)
     */
    public void ensureSingleTarget(final LifecycleTarget target) {
        if ((target.accountId() == null) == (target.organizationalUnitId() == null)) {
            throw new ApiException(
                HttpStatus.BAD_REQUEST.value(),
                I18nMessage.of("error.lifecycle.target_invalid")
            );
        }
    }

    /**
     * Rejects an action that only applies to an account when the request targets an organizational unit.
     *
     * @param target the targeted account or organizational unit
     * @param action the name of the action, used in the error message
     * @throws ApiException with key {@code error.lifecycle.account_only} (HTTP 400)
     */
    public void ensureAccountTarget(final LifecycleTarget target, final String action) {
        if (target.organizationalUnitId() != null) {
            throw new ApiException(
                HttpStatus.BAD_REQUEST.value(),
                I18nMessage.of("error.lifecycle.account_only",
                    Map.of("id", target.organizationalUnitId().toString(), "action", action))
            );
        }
    }

    /**
     * Rejects a request on an organizational unit that gives a field only applying to an account.
     *
     * @param target the targeted account or organizational unit
     * @param value  the value of the field
     * @param field  the name of the field, used in the error message
     * @throws ApiException with key {@code error.lifecycle.account_field} (HTTP 400)
     */
    public void ensureAbsentForOrganizationalUnit(final LifecycleTarget target, final Object value,
                                                  final String field) {
        if (target.organizationalUnitId() != null && value != null) {
            throw new ApiException(
                HttpStatus.BAD_REQUEST.value(),
                I18nMessage.of("error.lifecycle.account_field",
                    Map.of("id", target.organizationalUnitId().toString(), "field", field))
            );
        }
    }

    /**
     * Rejects a request on an account that misses a field required for an account.
     *
     * @param target the targeted account
     * @param value  the value of the field; a blank string counts as missing
     * @param field  the name of the field, used in the error message
     * @throws ApiException with key {@code error.lifecycle.field_required} (HTTP 400)
     */
    public void ensureRequired(final LifecycleTarget target, final Object value, final String field) {
        if (value == null || (value instanceof String text && text.isBlank())) {
            throw new ApiException(
                HttpStatus.BAD_REQUEST.value(),
                I18nMessage.of("error.lifecycle.field_required",
                    Map.of("id", String.valueOf(target.accountId()), "field", field))
            );
        }
    }
}
