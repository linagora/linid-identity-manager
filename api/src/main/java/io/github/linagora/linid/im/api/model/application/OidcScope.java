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

package io.github.linagora.linid.im.api.model.application;

import java.util.Arrays;
import java.util.Collection;
import java.util.List;
import java.util.Optional;

/**
 * Standard OpenID Connect scopes that an application can hold (OpenID Connect Core 1.0, 5.4).
 *
 * <p>Each scope adds its standard claims, rendered by sync-api from the templates of its configuration. The scopes are
 * stored and exchanged in lower case, as their {@link #value()}.</p>
 */
public enum OidcScope {

    /**
     * Scope of every OpenID Connect request, adding the {@code sub} claim.
     */
    OPENID("openid"),

    /**
     * Scope adding the claims of the default profile of the user, such as {@code name}.
     */
    PROFILE("profile"),

    /**
     * Scope adding the {@code email} and {@code email_verified} claims.
     */
    EMAIL("email"),

    /**
     * Scope adding the {@code address} claim.
     */
    ADDRESS("address"),

    /**
     * Scope adding the {@code phone_number} and {@code phone_number_verified} claims.
     */
    PHONE("phone");

    /**
     * Name of the scope, in lower case.
     */
    private final String value;

    /**
     * Creates a scope.
     *
     * @param value the name of the scope, in lower case
     */
    OidcScope(final String value) {
        this.value = value;
    }

    /**
     * Gives the name of the scope.
     *
     * @return the name of the scope, in lower case
     */
    public String value() {
        return value;
    }

    /**
     * Finds the scope of a name, which must be in lower case.
     *
     * @param value the name of the scope
     * @return the scope, or an empty optional when the name is not a standard scope
     */
    public static Optional<OidcScope> fromValue(final String value) {
        return Arrays.stream(values()).filter(scope -> scope.value.equals(value)).findFirst();
    }

    /**
     * Puts scopes in the standard order, the order of this enumeration (OpenID Connect Core 1.0, 5.4), whatever their
     * order.
     *
     * @param scopes the names of the scopes, standard and each given once
     * @return the names of the scopes, in the standard order
     */
    public static List<String> inStandardOrder(final Collection<String> scopes) {
        return Arrays.stream(values()).map(OidcScope::value).filter(scopes::contains).toList();
    }
}
