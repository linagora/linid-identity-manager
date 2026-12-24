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

import java.util.Set;
import tools.jackson.databind.JsonNode;

/**
 * JSON type of a standard OpenID Connect claim (OpenID Connect Core 1.0, 5.1).
 */
public enum ClaimType {

    /**
     * A JSON string.
     */
    STRING,

    /**
     * A JSON boolean, such as {@code email_verified}.
     */
    BOOLEAN,

    /**
     * A JSON number, such as {@code updated_at}, a number of seconds since the epoch.
     */
    NUMBER,

    /**
     * The JSON object of the {@code address} claim, whose members are strings among {@link #ADDRESS_MEMBERS}
     * (OpenID Connect Core 1.0, 5.1.1).
     */
    ADDRESS;

    /**
     * Members of the {@code address} claim.
     */
    public static final Set<String> ADDRESS_MEMBERS = Set.of("formatted", "street_address", "locality", "region",
        "postal_code", "country");

    /**
     * Tells whether a JSON value has this type. The members of an address are checked apart, member by member.
     *
     * @param value the JSON value, neither {@code null} nor a JSON null
     * @return {@code true} when the value has this type
     */
    public boolean matches(final JsonNode value) {
        return switch (this) {
            case STRING -> value.isString();
            case BOOLEAN -> value.isBoolean();
            case NUMBER -> value.isNumber();
            case ADDRESS -> value.isObject();
        };
    }
}
