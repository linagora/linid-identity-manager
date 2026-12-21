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

import static org.junit.jupiter.api.Assertions.assertDoesNotThrow;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;

import io.github.linagora.linid.im.corelib.exception.ApiException;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.stream.Stream;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.MethodSource;

@DisplayName("Test class: ApplicationScopesValidator")
class ApplicationScopesValidatorTest {

    private final ApplicationScopesValidator validator = new ApplicationScopesValidator();

    static Stream<List<String>> validScopes() {
        return Stream.of(List.of(), List.of("openid"), List.of("openid", "profile", "email", "address", "phone"),
            List.of("email", "openid"), List.of("profile"));
    }

    @ParameterizedTest
    @MethodSource("validScopes")
    @DisplayName("validate should accept standard scopes given once each, with or without openid, and an empty list")
    void testValidate_valid(final List<String> scopes) {
        assertDoesNotThrow(() -> validator.validate(scopes));
    }

    @Test
    @DisplayName("validate should reject a scope that is not a standard OpenID Connect scope, naming it")
    void testValidate_invalid() {
        var exception = assertThrows(ApiException.class, () -> validator.validate(List.of("openid", "groups")));

        assertEquals(400, exception.getStatusCode());
        assertEquals("error.application.scope.invalid", exception.getError().key());
        assertEquals(Map.of("scope", "groups"), exception.getError().context());
    }

    @Test
    @DisplayName("validate should reject a scope in upper case, the scopes being lower case")
    void testValidate_upperCase() {
        var exception = assertThrows(ApiException.class, () -> validator.validate(List.of("OPENID")));

        assertEquals("error.application.scope.invalid", exception.getError().key());
        assertEquals(Map.of("scope", "OPENID"), exception.getError().context());
    }

    @Test
    @DisplayName("validate should reject a null scope as invalid")
    void testValidate_nullScope() {
        var scopes = new ArrayList<String>();
        scopes.add("openid");
        scopes.add(null);

        var exception = assertThrows(ApiException.class, () -> validator.validate(scopes));

        assertEquals("error.application.scope.invalid", exception.getError().key());
        assertEquals(Map.of("scope", "null"), exception.getError().context());
    }

    @Test
    @DisplayName("validate should reject a scope given more than once, naming it")
    void testValidate_duplicate() {
        var exception = assertThrows(ApiException.class, () -> validator.validate(List.of("openid", "openid")));

        assertEquals(400, exception.getStatusCode());
        assertEquals("error.application.scope.duplicate", exception.getError().key());
        assertEquals(Map.of("scope", "openid"), exception.getError().context());
    }

    @Test
    @DisplayName("validate should report an invalid scope before a duplicate one")
    void testValidate_order() {
        var exception = assertThrows(ApiException.class, () -> validator.validate(List.of("groups", "groups")));

        assertEquals("error.application.scope.invalid", exception.getError().key());
    }
}
