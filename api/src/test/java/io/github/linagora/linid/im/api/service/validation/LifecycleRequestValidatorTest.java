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

import io.github.linagora.linid.im.api.model.lifecycle.LifecycleReactivationRecord;
import io.github.linagora.linid.im.corelib.exception.ApiException;
import java.time.OffsetDateTime;
import java.util.UUID;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.NullSource;
import org.junit.jupiter.params.provider.ValueSource;

import static org.junit.jupiter.api.Assertions.assertDoesNotThrow;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;

@DisplayName("Test class: LifecycleRequestValidator")
class LifecycleRequestValidatorTest {

    private static final UUID ACCOUNT_ID = UUID.fromString("00000000-0000-0000-0000-0000000000aa");
    private static final UUID OU_ID = UUID.fromString("00000000-0000-0000-0000-0000000000bb");

    private final LifecycleRequestValidator validator = new LifecycleRequestValidator();

    private static LifecycleReactivationRecord target(final UUID accountId, final UUID organizationalUnitId) {
        return new LifecycleReactivationRecord(accountId, organizationalUnitId, "comment", null);
    }

    @Test
    @DisplayName("ensureSingleTarget should accept an account or an organizational unit")
    void testEnsureSingleTarget_shouldAcceptOneTarget() {
        assertDoesNotThrow(() -> validator.ensureSingleTarget(target(ACCOUNT_ID, null)));
        assertDoesNotThrow(() -> validator.ensureSingleTarget(target(null, OU_ID)));
    }

    @Test
    @DisplayName("ensureSingleTarget should throw 400 without target")
    void testEnsureSingleTarget_shouldThrowWithoutTarget() {
        ApiException ex = assertThrows(ApiException.class, () -> validator.ensureSingleTarget(target(null, null)));

        assertEquals(400, ex.getStatusCode());
        assertEquals("error.lifecycle.target_invalid", ex.getError().key());
    }

    @Test
    @DisplayName("ensureSingleTarget should throw 400 with both an account and an organizational unit")
    void testEnsureSingleTarget_shouldThrowWithBothTargets() {
        ApiException ex = assertThrows(ApiException.class,
            () -> validator.ensureSingleTarget(target(ACCOUNT_ID, OU_ID)));

        assertEquals(400, ex.getStatusCode());
        assertEquals("error.lifecycle.target_invalid", ex.getError().key());
    }

    @Test
    @DisplayName("ensureAccountTarget should accept an account")
    void testEnsureAccountTarget_shouldAcceptAccount() {
        assertDoesNotThrow(() -> validator.ensureAccountTarget(target(ACCOUNT_ID, null), "deactivate"));
    }

    @Test
    @DisplayName("ensureAccountTarget should throw 400 with the action for an organizational unit")
    void testEnsureAccountTarget_shouldThrowForOrganizationalUnit() {
        ApiException ex = assertThrows(ApiException.class,
            () -> validator.ensureAccountTarget(target(null, OU_ID), "deactivate"));

        assertEquals(400, ex.getStatusCode());
        assertEquals("error.lifecycle.account_only", ex.getError().key());
        assertEquals(OU_ID.toString(), ex.getError().context().get("id"));
        assertEquals("deactivate", ex.getError().context().get("action"));
    }

    @Test
    @DisplayName("ensureAbsentForOrganizationalUnit should accept a field given for an account, or left out for an "
        + "organizational unit")
    void testEnsureAbsentForOrganizationalUnit_shouldAcceptAllowedCases() {
        OffsetDateTime value = OffsetDateTime.now();

        assertDoesNotThrow(() -> validator.ensureAbsentForOrganizationalUnit(target(ACCOUNT_ID, null), value, "f"));
        assertDoesNotThrow(() -> validator.ensureAbsentForOrganizationalUnit(target(null, OU_ID), null, "f"));
    }

    @Test
    @DisplayName("ensureAbsentForOrganizationalUnit should throw 400 with the field when it is given for an "
        + "organizational unit")
    void testEnsureAbsentForOrganizationalUnit_shouldThrowForOrganizationalUnit() {
        ApiException ex = assertThrows(ApiException.class,
            () -> validator.ensureAbsentForOrganizationalUnit(target(null, OU_ID), OffsetDateTime.now(),
                "validityEnd"));

        assertEquals(400, ex.getStatusCode());
        assertEquals("error.lifecycle.account_field", ex.getError().key());
        assertEquals("validityEnd", ex.getError().context().get("field"));
    }

    @Test
    @DisplayName("ensureRequired should accept a given value")
    void testEnsureRequired_shouldAcceptValue() {
        assertDoesNotThrow(() -> validator.ensureRequired(target(ACCOUNT_ID, null), "REASON", "reason"));
        assertDoesNotThrow(() -> validator.ensureRequired(target(ACCOUNT_ID, null), OffsetDateTime.now(), "at"));
    }

    @ParameterizedTest
    @NullSource
    @ValueSource(strings = {"", "  "})
    @DisplayName("ensureRequired should throw 400 with the field when the value is missing or blank")
    void testEnsureRequired_shouldThrowWhenMissing(final String value) {
        ApiException ex = assertThrows(ApiException.class,
            () -> validator.ensureRequired(target(ACCOUNT_ID, null), value, "reason"));

        assertEquals(400, ex.getStatusCode());
        assertEquals("error.lifecycle.field_required", ex.getError().key());
        assertEquals(ACCOUNT_ID.toString(), ex.getError().context().get("id"));
        assertEquals("reason", ex.getError().context().get("field"));
    }
}
