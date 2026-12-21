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

package io.github.linagora.linid.im.sync.service;

import static org.junit.jupiter.api.Assertions.assertDoesNotThrow;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

import io.github.linagora.linid.im.sync.config.SyncDataProperties;
import java.io.IOException;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.stream.Stream;
import org.apache.commons.lang3.exception.ExceptionUtils;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.Arguments;
import org.junit.jupiter.params.provider.MethodSource;
import org.springframework.boot.context.properties.bind.Binder;
import org.springframework.boot.context.properties.source.ConfigurationPropertySources;
import org.springframework.boot.env.YamlPropertySourceLoader;
import org.springframework.core.io.ClassPathResource;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;
import tools.jackson.databind.node.ObjectNode;

@DisplayName("Test class: ScopeClaimsServiceImpl")
class ScopeClaimsServiceImplTest {

    private static final JsonMapper JSON = JsonMapper.builder().build();

    /**
     * Templates of the scopes given by default in application.yaml.
     */
    private static Map<String, String> defaultTemplates;

    @BeforeAll
    static void loadDefaultTemplates() throws IOException {
        var sources = new YamlPropertySourceLoader().load("application", new ClassPathResource("application.yaml"));
        var binder = new Binder(ConfigurationPropertySources.from(sources));

        defaultTemplates = binder.bind("sync-data.job", SyncDataProperties.class).get().scopes();
    }

    private static ScopeClaimsServiceImpl service(final Map<String, String> templates) {
        return new ScopeClaimsServiceImpl(new SyncDataProperties(Map.of(), null, templates), new JinjaServiceImpl(),
            JSON);
    }

    private static Map<String, String> defaultsWith(final String scope, final String template) {
        var templates = new HashMap<>(defaultTemplates);
        templates.put(scope, template);
        return templates;
    }

    /**
     * Wraps a template so that it gives its claims only with a payload holding {@code render}: the startup check,
     * which renders the templates with an empty payload, then accepts it, and the check of the claims of an account
     * can be tested.
     */
    private static String whenRendered(final String template) {
        return "{% if payload.render %}" + template + "{% else %}{}{% endif %}";
    }

    private static Map<String, Object> rendered() {
        return context(Map.of("render", true));
    }

    private static Map<String, Object> context(final Map<String, Object> payload) {
        return Map.of("payload", payload, "allow", true, "roles", List.of("editor"));
    }

    private static JsonNode json(final String text) {
        return JSON.readTree(text);
    }

    @Test
    @DisplayName("render should give the standard claims of each scope with the default templates")
    void testRender_defaultTemplates() {
        var service = service(defaultTemplates);
        var context = context(Map.of("external_id", "jdoe", "firstname", "John", "lastname", "Doe", "email",
            "jdoe@example.com"));

        assertEquals(json("{\"sub\":\"jdoe\"}"), service.render("openid", context));
        assertEquals(json("{\"name\":\"John Doe\",\"given_name\":\"John\",\"family_name\":\"Doe\"}"),
            service.render("profile", context));
        assertEquals(json("{\"email\":\"jdoe@example.com\",\"email_verified\":true}"),
            service.render("email", context));
        assertEquals(json("{}"), service.render("address", context));
        assertEquals(json("{}"), service.render("phone", context));
    }

    @Test
    @DisplayName("render should give no profile nor email claim with the default templates when the payload has no "
        + "name nor email")
    void testRender_defaultTemplates_missingValues() {
        var service = service(defaultTemplates);
        var context = context(Map.of("external_id", "jdoe"));

        assertEquals(json("{}"), service.render("profile", context));
        assertEquals(json("{}"), service.render("email", context));
    }

    @Test
    @DisplayName("render should give the address and phone claims with the default templates when the payload has "
        + "them")
    void testRender_defaultTemplates_addressAndPhone() {
        var service = service(defaultTemplates);
        var context = context(Map.of("external_id", "jdoe", "address", Map.of("locality", "Paris"), "phone_number",
            "+33 1 23 45 67 89"));

        assertEquals(json("{\"address\":{\"locality\":\"Paris\"}}"), service.render("address", context));
        assertEquals(json("{\"phone_number\":\"+33 1 23 45 67 89\"}"), service.render("phone", context));
    }

    @Test
    @DisplayName("render should leave out the claims rendered as null or as an empty string")
    void testRender_leavesOutNullAndEmpty() {
        var service = service(defaultsWith("profile",
            "{ \"nickname\": null, \"locale\": \"\", \"website\": \"https://x\" }"));

        assertEquals(json("{\"website\":\"https://x\"}"), service.render("profile", context(Map.of())));
    }

    @Test
    @DisplayName("render should refuse a claim that is not one of the claims of the scope, naming both")
    void testRender_claimOutsideScope() {
        var service = service(defaultsWith("profile", whenRendered("{ \"email\": \"a@b.c\" }")));

        var exception = assertThrows(IllegalArgumentException.class, () -> service.render("profile", rendered()));

        assertTrue(exception.getMessage().contains("'profile'"), exception.getMessage());
        assertTrue(exception.getMessage().contains("'email'"), exception.getMessage());
    }

    @Test
    @DisplayName("render should refuse a claim outside the scope even when it is rendered as null")
    void testRender_claimOutsideScopeRenderedAsNull() {
        var service = service(defaultsWith("email", whenRendered("{ \"mail\": null }")));

        var exception = assertThrows(IllegalArgumentException.class, () -> service.render("email", rendered()));

        assertTrue(exception.getMessage().contains("'mail'"), exception.getMessage());
    }

    static Stream<Arguments> wrongTypes() {
        return Stream.of(
            Arguments.of("email", "{ \"email_verified\": \"true\" }", "email_verified"),
            Arguments.of("email", "{ \"email\": 12 }", "email"),
            Arguments.of("profile", "{ \"updated_at\": \"2026\" }", "updated_at"),
            Arguments.of("profile", "{ \"name\": [\"John\"] }", "name"),
            Arguments.of("phone", "{ \"phone_number\": 33 }", "phone_number"),
            Arguments.of("phone", "{ \"phone_number_verified\": 1 }", "phone_number_verified"),
            Arguments.of("openid", "{ \"sub\": 42 }", "sub"));
    }

    @ParameterizedTest
    @MethodSource("wrongTypes")
    @DisplayName("render should refuse a claim of another type than its OpenID Connect type, naming it")
    void testRender_wrongType(final String scope, final String template, final String claim) {
        var service = service(defaultsWith(scope, whenRendered(template)));

        var exception = assertThrows(IllegalArgumentException.class, () -> service.render(scope, rendered()));

        assertTrue(exception.getMessage().contains("'" + claim + "'"), exception.getMessage());
    }

    @Test
    @DisplayName("render should name the expected type of a claim of another type, whatever the default locale")
    void testRender_wrongTypeMessage() {
        var service = service(defaultsWith("phone", whenRendered("{ \"phone_number\": 33 }")));
        var defaultLocale = Locale.getDefault();
        Locale.setDefault(Locale.forLanguageTag("tr"));
        try {
            var exception = assertThrows(IllegalArgumentException.class, () -> service.render("phone", rendered()));

            assertTrue(exception.getMessage().contains("'phone_number' of the scope 'phone' is not of type string"),
                exception.getMessage());
        } finally {
            Locale.setDefault(defaultLocale);
        }
    }

    @Test
    @DisplayName("render should keep a number for updated_at and booleans for the verified claims")
    void testRender_validTypes() {
        var profile = service(defaultsWith("profile", "{ \"updated_at\": 1767225600 }"));
        var phone = service(defaultsWith("phone", "{ \"phone_number\": \"+33\", \"phone_number_verified\": false }"));

        assertEquals(json("{\"updated_at\":1767225600}"), profile.render("profile", context(Map.of())));
        assertEquals(json("{\"phone_number\":\"+33\",\"phone_number_verified\":false}"),
            phone.render("phone", context(Map.of())));
    }

    @Test
    @DisplayName("render should keep the decimal numbers exactly as written")
    void testRender_decimalNumber() {
        var profile = service(defaultsWith("profile", "{ \"updated_at\": 1767225600.0000000000000000001 }"));

        assertEquals("{\"updated_at\":1767225600.0000000000000000001}",
            JSON.writeValueAsString(profile.render("profile", context(Map.of()))));
    }

    @Test
    @DisplayName("render should leave out the null and empty members of the address, and the address left empty")
    void testRender_address() {
        var partial = service(defaultsWith("address",
            "{ \"address\": { \"locality\": \"Paris\", \"region\": null, \"country\": \"\" } }"));
        var empty = service(defaultsWith("address", "{ \"address\": { \"region\": null } }"));

        assertEquals(json("{\"address\":{\"locality\":\"Paris\"}}"), partial.render("address", context(Map.of())));
        assertEquals(json("{}"), empty.render("address", context(Map.of())));
    }

    @Test
    @DisplayName("render should refuse an address member that is not a member of the OpenID Connect address")
    void testRender_addressUnknownMember() {
        var service = service(defaultsWith("address", whenRendered("{ \"address\": { \"city\": \"Paris\" } }")));

        var exception = assertThrows(IllegalArgumentException.class, () -> service.render("address", rendered()));

        assertTrue(exception.getMessage().contains("'city'"), exception.getMessage());
    }

    @Test
    @DisplayName("render should refuse an address that is not an object, or whose member is not a string")
    void testRender_addressWrongType() {
        var notObject = service(defaultsWith("address", whenRendered("{ \"address\": \"Paris\" }")));
        var memberNotString = service(defaultsWith("address",
            whenRendered("{ \"address\": { \"postal_code\": 75001 } }")));

        assertThrows(IllegalArgumentException.class, () -> notObject.render("address", rendered()));
        var exception = assertThrows(IllegalArgumentException.class,
            () -> memberNotString.render("address", rendered()));
        assertTrue(exception.getMessage().contains("'postal_code'"), exception.getMessage());
    }

    @Test
    @DisplayName("render should refuse a template not rendered as a JSON object, naming the scope in the root cause "
        + "message, the one the pairError alert logs")
    void testRender_notObject() {
        var array = service(defaultsWith("email", whenRendered("[]")));
        var notJson = service(defaultsWith("email", whenRendered("{ \"email\": {{ payload.email }} }")));

        var exception = assertThrows(IllegalArgumentException.class, () -> array.render("email", rendered()));
        assertTrue(exception.getMessage().contains("'email'"), exception.getMessage());
        exception = assertThrows(IllegalArgumentException.class,
            () -> notJson.render("email", context(Map.of("render", true, "email", "a@b.c"))));
        var rootCauseMessage = ExceptionUtils.getRootCauseMessage(exception);
        assertTrue(rootCauseMessage.contains("'email'"), rootCauseMessage);
    }

    @Test
    @DisplayName("render should require the sub claim for the scope openid")
    void testRender_subRequired() {
        var service = service(defaultTemplates);

        var exception = assertThrows(IllegalArgumentException.class,
            () -> service.render("openid", context(Map.of())));

        assertTrue(exception.getMessage().contains("'sub'"), exception.getMessage());
    }

    @Test
    @DisplayName("render should refuse a sub over 255 characters or with a character that is not ASCII")
    void testRender_subInvalid() {
        var service = service(defaultTemplates);

        assertThrows(IllegalArgumentException.class,
            () -> service.render("openid", context(Map.of("external_id", "a".repeat(256)))));
        assertThrows(IllegalArgumentException.class,
            () -> service.render("openid", context(Map.of("external_id", "jérôme"))));
        assertEquals(json("{\"sub\":\"" + "a".repeat(255) + "\"}"),
            service.render("openid", context(Map.of("external_id", "a".repeat(255)))));
    }

    @Test
    @DisplayName("checkSub should accept a valid sub, and refuse a missing sub or one that is not a string")
    void testCheckSub() {
        var service = service(defaultTemplates);

        assertDoesNotThrow(() -> service.checkSub((ObjectNode) json("{\"sub\":\"jdoe\"}")));
        for (String claims : List.of("{}", "{\"sub\":42}", "{\"sub\":[\"jdoe\"]}")) {
            var exception = assertThrows(IllegalArgumentException.class,
                () -> service.checkSub((ObjectNode) json(claims)));
            assertTrue(exception.getMessage().contains("'sub'"), exception.getMessage());
        }
    }

    @Test
    @DisplayName("render should refuse a scope that is not a standard scope")
    void testRender_unknownScope() {
        var service = service(defaultTemplates);

        var exception = assertThrows(IllegalArgumentException.class, () -> service.render("groups", context(Map.of())));

        assertTrue(exception.getMessage().contains("'groups'"), exception.getMessage());
    }

    @Test
    @DisplayName("the constructor should accept the default templates, though the empty payload gives no sub")
    void testConstructor_defaultTemplates() {
        assertDoesNotThrow(() -> service(defaultTemplates));
        assertEquals(5, defaultTemplates.size());
    }

    @Test
    @DisplayName("the constructor should refuse a configuration without the template of a standard scope")
    void testConstructor_missingStandardScope() {
        var templates = new HashMap<>(defaultTemplates);
        templates.remove("phone");

        var exception = assertThrows(IllegalStateException.class, () -> service(templates));

        assertTrue(exception.getMessage().startsWith("sync-data.job.scopes"), exception.getMessage());
        assertTrue(exception.getMessage().contains("'phone'"), exception.getMessage());
    }

    @Test
    @DisplayName("the constructor should refuse a configuration naming a scope that is not standard")
    void testConstructor_nonStandardScope() {
        var exception = assertThrows(IllegalStateException.class, () -> service(defaultsWith("groups", "{}")));

        assertTrue(exception.getMessage().startsWith("sync-data.job.scopes"), exception.getMessage());
        assertTrue(exception.getMessage().contains("'groups'"), exception.getMessage());
    }

    @Test
    @DisplayName("the constructor should refuse a template giving a claim outside its scope")
    void testConstructor_invalidTemplate() {
        var exception = assertThrows(IllegalStateException.class,
            () -> service(defaultsWith("profile", "{ \"fullname\": {{ payload.firstname | tojson }} }")));

        assertTrue(exception.getMessage().startsWith("sync-data.job.scopes"), exception.getMessage());
        assertTrue(exception.getMessage().contains("'fullname'"), exception.getMessage());
    }

    @Test
    @DisplayName("the constructor should refuse a template not rendered as a JSON object, or giving a claim of the "
        + "wrong type")
    void testConstructor_notObjectOrWrongType() {
        var notObject = assertThrows(IllegalStateException.class, () -> service(defaultsWith("email", "[]")));
        var wrongType = assertThrows(IllegalStateException.class,
            () -> service(defaultsWith("email", "{ \"email_verified\": \"yes\" }")));

        assertTrue(notObject.getMessage().contains("'email'"), notObject.getMessage());
        assertTrue(wrongType.getMessage().contains("'email_verified'"), wrongType.getMessage());
    }

    @Test
    @DisplayName("the constructor should refuse a template with a syntax error, naming its scope")
    void testConstructor_templateSyntaxError() {
        var exception = assertThrows(IllegalStateException.class,
            () -> service(defaultsWith("profile", "{ \"name\": {{ payload.firstname | tojson }")));

        assertTrue(exception.getMessage().startsWith("sync-data.job.scopes"), exception.getMessage());
        assertTrue(exception.getMessage().contains("'profile'"), exception.getMessage());
    }
}
