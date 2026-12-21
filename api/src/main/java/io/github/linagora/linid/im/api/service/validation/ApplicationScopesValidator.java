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

import io.github.linagora.linid.im.api.model.application.OidcScope;
import io.github.linagora.linid.im.corelib.exception.ApiException;
import io.github.linagora.linid.im.corelib.i18n.I18nMessage;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;

/**
 * Validator of the scopes of an application.
 *
 * <p>The scopes are standard OpenID Connect scopes ({@link OidcScope}), each given once. {@code openid} can be omitted:
 * the service adds it to the scopes of every application.</p>
 */
@Component
public class ApplicationScopesValidator {

    /**
     * Checks the scopes of an application.
     *
     * @param scopes the scopes, not {@code null}
     * @throws ApiException with status 400 when a scope is not standard ({@code error.application.scope.invalid})
     *                      or is given more than once ({@code error.application.scope.duplicate})
     */
    public void validate(final List<String> scopes) {
        for (String scope : scopes) {
            if (OidcScope.fromValue(scope).isEmpty()) {
                throw invalidScopes("error.application.scope.invalid", String.valueOf(scope));
            }
        }

        Set<String> seen = new HashSet<>();
        for (String scope : scopes) {
            if (!seen.add(scope)) {
                throw invalidScopes("error.application.scope.duplicate", scope);
            }
        }
    }

    /**
     * Builds the error of a refused scope.
     *
     * @param key   the i18n key of the error
     * @param scope the refused scope
     * @return the error, with status 400
     */
    private static ApiException invalidScopes(final String key, final String scope) {
        return new ApiException(HttpStatus.BAD_REQUEST.value(), I18nMessage.of(key, Map.of("scope", scope)));
    }
}
