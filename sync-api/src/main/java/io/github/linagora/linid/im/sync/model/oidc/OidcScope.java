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

package io.github.linagora.linid.im.sync.model.oidc;

import java.util.Arrays;
import java.util.Collections;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.Optional;

/**
 * Standard OpenID Connect scopes and the claims that each of them may produce (OpenID Connect Core 1.0, 5.4), with
 * their types (5.1). The scope {@code openid} produces the {@code sub} claim.
 */
public enum OidcScope {

    /**
     * Scope of every OpenID Connect request, producing the required {@code sub} claim.
     */
    OPENID("openid", claims("sub", ClaimType.STRING)),

    /**
     * Scope of the claims of the default profile of the user.
     */
    PROFILE("profile", claims(
        "name", ClaimType.STRING,
        "family_name", ClaimType.STRING,
        "given_name", ClaimType.STRING,
        "middle_name", ClaimType.STRING,
        "nickname", ClaimType.STRING,
        "preferred_username", ClaimType.STRING,
        "profile", ClaimType.STRING,
        "picture", ClaimType.STRING,
        "website", ClaimType.STRING,
        "gender", ClaimType.STRING,
        "birthdate", ClaimType.STRING,
        "zoneinfo", ClaimType.STRING,
        "locale", ClaimType.STRING,
        "updated_at", ClaimType.NUMBER)),

    /**
     * Scope of the e-mail address of the user.
     */
    EMAIL("email", claims("email", ClaimType.STRING, "email_verified", ClaimType.BOOLEAN)),

    /**
     * Scope of the postal address of the user.
     */
    ADDRESS("address", claims("address", ClaimType.ADDRESS)),

    /**
     * Scope of the phone number of the user.
     */
    PHONE("phone", claims("phone_number", ClaimType.STRING, "phone_number_verified", ClaimType.BOOLEAN));

    /**
     * Name of the scope, in lower case.
     */
    private final String value;

    /**
     * Claims that the scope may produce, with their types.
     */
    private final Map<String, ClaimType> claims;

    /**
     * Creates a scope.
     *
     * @param value  the name of the scope, in lower case
     * @param claims the claims that the scope may produce, with their types
     */
    OidcScope(final String value, final Map<String, ClaimType> claims) {
        this.value = value;
        this.claims = claims;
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
     * Gives the claims that the scope may produce.
     *
     * @return the claims, with their types, in the order of OpenID Connect Core 1.0, 5.4
     */
    public Map<String, ClaimType> claims() {
        return claims;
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
     * Builds the claims of a scope from claim names and types given in turn.
     *
     * @param namesAndTypes claim names, each followed by its {@link ClaimType}
     * @return the claims, in the given order, unmodifiable
     */
    private static Map<String, ClaimType> claims(final Object... namesAndTypes) {
        Map<String, ClaimType> claims = new LinkedHashMap<>();
        for (int i = 0; i < namesAndTypes.length; i += 2) {
            claims.put((String) namesAndTypes[i], (ClaimType) namesAndTypes[i + 1]);
        }
        return Collections.unmodifiableMap(claims);
    }
}
