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

import jakarta.annotation.PostConstruct;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.sql.init.dependency.DependsOnDatabaseInitialization;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Component;

import java.util.ArrayList;

/**
 * Checks at startup that the database user of the API ({@code DATABASE_USER}) is subject to the Row-Level Security
 * (RLS) policies and cannot create or drop tables.
 *
 * <p>A superuser, a user with the {@code BYPASSRLS} attribute and the owner of a table ignore the policies without
 * any error: every caller would read every row. The owner of the database owns the {@code public} schema, and the
 * owner of this schema can drop a table, then create it again without its policies; a user allowed to create objects
 * in this schema can add tables and functions next to those of the migrations. A user that is not a member of
 * {@code linid_runtime_role} cannot run the {@code SECURITY DEFINER} functions of the API, so that every
 * authenticated request fails. The API refuses to start in all these cases, naming each condition that is not
 * met.</p>
 *
 * <p>Runs once the migrations are done, since they create {@code linid_runtime_role} and the tables.</p>
 */
@Component
@DependsOnDatabaseInitialization
@RequiredArgsConstructor
public class DatabaseUserCheck {

    /**
     * Query reading the conditions for the user of the connection.
     *
     * <p>{@code pg_has_role(..., 'USAGE')} is true for a role and for the users that inherit its privileges: a member
     * of the owner of a table, of the database or of the schema has the same rights as this owner.</p>
     */
    private static final String CHECK_QUERY = """
        SELECT current_user AS name,
               rolsuper AS superuser,
               rolbypassrls AS bypass_rls,
               EXISTS (SELECT 1
                       FROM pg_class
                       WHERE relnamespace = 'public'::regnamespace
                         AND relkind IN ('r', 'p')
                         AND pg_has_role(relowner, 'USAGE')) AS table_owner,
               pg_has_role((SELECT datdba
                            FROM pg_database
                            WHERE datname = current_database()), 'USAGE') AS database_owner,
               pg_has_role((SELECT nspowner
                            FROM pg_namespace
                            WHERE nspname = 'public'), 'USAGE') AS schema_owner,
               has_schema_privilege('public', 'CREATE') AS schema_create,
               pg_has_role('linid_runtime_role', 'USAGE') AS runtime_role
        FROM pg_roles
        WHERE rolname = current_user
        """;

    /**
     * JDBC template running the query with the database user of the API.
     */
    private final JdbcTemplate jdbcTemplate;

    /**
     * Checks the database user of the API at startup.
     *
     * @throws IllegalStateException if the user ignores the RLS policies, can create or drop tables, or is not a
     *                               member of {@code linid_runtime_role}
     */
    @PostConstruct
    public void check() {
        var user = jdbcTemplate.queryForMap(CHECK_QUERY);
        var problems = new ArrayList<String>();

        if ((boolean) user.get("superuser")) {
            problems.add("is a superuser");
        }
        if ((boolean) user.get("bypass_rls")) {
            problems.add("has the BYPASSRLS attribute");
        }
        if ((boolean) user.get("table_owner")) {
            problems.add("owns tables of the public schema, directly or through one of its roles");
        }
        if ((boolean) user.get("database_owner")) {
            problems.add("owns the database, directly or through one of its roles");
        }
        if ((boolean) user.get("schema_owner")) {
            problems.add("owns the public schema, directly or through one of its roles");
        }
        if ((boolean) user.get("schema_create")) {
            problems.add("can create objects in the public schema");
        }
        if (!(boolean) user.get("runtime_role")) {
            problems.add("is not a member of linid_runtime_role");
        }

        if (!problems.isEmpty()) {
            throw new IllegalStateException(String.format(
                "The database user '%s' of the API (DATABASE_USER) %s. It must be subject to the Row-Level Security "
                    + "policies, unable to create or drop tables, and a member of linid_runtime_role: see the "
                    + "Row-Level Security section of the README of the API.",
                user.get("name"),
                String.join(", ", problems)
            ));
        }
    }
}
