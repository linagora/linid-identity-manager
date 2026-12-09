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

package io.github.linagora.linid.im.api.config;

import static org.junit.jupiter.api.Assertions.assertDoesNotThrow;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertInstanceOf;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.when;

import java.util.HashMap;
import java.util.Map;
import java.util.stream.Stream;
import org.apache.commons.lang3.exception.ExceptionUtils;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.Arguments;
import org.junit.jupiter.params.provider.MethodSource;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.boot.test.context.runner.ApplicationContextRunner;
import org.springframework.jdbc.core.JdbcTemplate;

@ExtendWith(MockitoExtension.class)
@DisplayName("Test class: DatabaseUserCheck")
class DatabaseUserCheckTest {

    private static final String ADVICE = ". It must be subject to the Row-Level Security policies, unable to create "
        + "or drop tables, and a member of linid_runtime_role: see the Row-Level Security section of the README of the "
        + "API.";

    @Mock
    private JdbcTemplate jdbcTemplate;

    @InjectMocks
    private DatabaseUserCheck databaseUserCheck;

    /**
     * Context starting the check, as at the startup of the API.
     */
    private final ApplicationContextRunner contextRunner = new ApplicationContextRunner()
        .withBean(JdbcTemplate.class, () -> jdbcTemplate)
        .withUserConfiguration(DatabaseUserCheck.class);

    /**
     * Returns the row read for a user subject to the policies, unable to create or drop tables and member of
     * linid_runtime_role.
     *
     * @return the row of the user, which the tests can change
     */
    private static Map<String, Object> validUser() {
        var user = new HashMap<String, Object>();
        user.put("name", "linid_user");
        user.put("superuser", false);
        user.put("bypass_rls", false);
        user.put("table_owner", false);
        user.put("database_owner", false);
        user.put("schema_owner", false);
        user.put("schema_create", false);
        user.put("runtime_role", true);
        return user;
    }

    static Stream<Arguments> unmetConditions() {
        return Stream.of(
            Arguments.of("superuser", true, "is a superuser"),
            Arguments.of("bypass_rls", true, "has the BYPASSRLS attribute"),
            Arguments.of("table_owner", true, "owns tables of the public schema, directly or through one of its roles"),
            Arguments.of("database_owner", true, "owns the database, directly or through one of its roles"),
            Arguments.of("schema_owner", true, "owns the public schema, directly or through one of its roles"),
            Arguments.of("schema_create", true, "can create objects in the public schema"),
            Arguments.of("runtime_role", false, "is not a member of linid_runtime_role")
        );
    }

    @Test
    @DisplayName("test check: should accept a user subject to the policies, unable to create or drop tables and "
        + "member of linid_runtime_role")
    void testCheckWithValidUser() {
        when(jdbcTemplate.queryForMap(anyString())).thenReturn(validUser());

        assertDoesNotThrow(() -> databaseUserCheck.check());
    }

    @ParameterizedTest
    @MethodSource("unmetConditions")
    @DisplayName("test check: should refuse a user that does not meet one condition, naming it")
    void testCheckWithUnmetCondition(final String column, final boolean value, final String problem) {
        var user = validUser();
        user.put(column, value);
        when(jdbcTemplate.queryForMap(anyString())).thenReturn(user);

        var exception = assertThrows(IllegalStateException.class, () -> databaseUserCheck.check());

        assertEquals("The database user 'linid_user' of the API (DATABASE_USER) " + problem + ADVICE,
            exception.getMessage());
    }

    @Test
    @DisplayName("test check: should name every condition that is not met")
    void testCheckWithEveryConditionUnmet() {
        when(jdbcTemplate.queryForMap(anyString())).thenReturn(Map.of(
            "name", "admin",
            "superuser", true,
            "bypass_rls", true,
            "table_owner", true,
            "database_owner", true,
            "schema_owner", true,
            "schema_create", true,
            "runtime_role", false
        ));

        var exception = assertThrows(IllegalStateException.class, () -> databaseUserCheck.check());

        assertEquals("The database user 'admin' of the API (DATABASE_USER) is a superuser, has the BYPASSRLS "
            + "attribute, owns tables of the public schema, directly or through one of its roles, owns the database, "
            + "directly or through one of its roles, owns the public schema, directly or through one of its roles, can "
            + "create objects in the public schema, is not a member of linid_runtime_role" + ADVICE,
            exception.getMessage());
    }

    @Test
    @DisplayName("test startup: should start when the database user meets every condition")
    void testStartupWithValidUser() {
        when(jdbcTemplate.queryForMap(anyString())).thenReturn(validUser());

        contextRunner.run(context -> {
            assertNull(context.getStartupFailure());
            assertNotNull(context.getBean(DatabaseUserCheck.class));
        });
    }

    @Test
    @DisplayName("test startup: should refuse to start when the database user ignores the policies")
    void testStartupWithUserIgnoringPolicies() {
        var user = validUser();
        user.put("bypass_rls", true);
        when(jdbcTemplate.queryForMap(anyString())).thenReturn(user);

        contextRunner.run(context -> {
            var cause = ExceptionUtils.getRootCause(context.getStartupFailure());

            assertInstanceOf(IllegalStateException.class, cause);
            assertEquals("The database user 'linid_user' of the API (DATABASE_USER) has the BYPASSRLS attribute"
                + ADVICE, cause.getMessage());
        });
    }
}
