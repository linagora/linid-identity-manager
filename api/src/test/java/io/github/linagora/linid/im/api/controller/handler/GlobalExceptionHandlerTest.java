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

package io.github.linagora.linid.im.api.controller.handler;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertSame;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

import ch.qos.logback.classic.Level;
import ch.qos.logback.classic.Logger;
import ch.qos.logback.classic.spi.ILoggingEvent;
import ch.qos.logback.core.read.ListAppender;
import io.github.linagora.linid.im.api.controller.AccountController;
import io.github.linagora.linid.im.api.model.account.AccountRecord;
import io.github.linagora.linid.im.api.model.user.UserPrincipal;
import io.github.linagora.linid.im.corelib.exception.ApiException;
import io.github.linagora.linid.im.corelib.i18n.I18nMessage;
import io.github.linagora.linid.im.corelib.i18n.I18nService;
import java.sql.SQLException;
import java.util.Map;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.Mockito;
import org.mockito.junit.jupiter.MockitoExtension;
import org.hibernate.HibernateException;
import org.hibernate.exception.AuthException;
import org.slf4j.LoggerFactory;
import org.springframework.core.MethodParameter;
import org.springframework.http.ResponseEntity;
import org.springframework.orm.jpa.JpaSystemException;
import org.springframework.validation.BeanPropertyBindingResult;
import org.springframework.validation.FieldError;
import org.springframework.web.bind.MethodArgumentNotValidException;

@ExtendWith(MockitoExtension.class)
@DisplayName("Test class: GlobalExceptionHandler")
class GlobalExceptionHandlerTest {

  @Mock
  private I18nService i18nService;

  @InjectMocks
  private GlobalExceptionHandler handler;

  private ListAppender<ILoggingEvent> logAppender;

  @BeforeEach
  void setUp() {
    logAppender = new ListAppender<>();
    logAppender.start();
    ((Logger) LoggerFactory.getLogger(GlobalExceptionHandler.class)).addAppender(logAppender);
  }

  @Test
  @DisplayName("Should return structured response with correct fields")
  void testHandleApiException_shouldReturnStructuredResponse() {
    var exception = new ApiException(400, I18nMessage.of("error.key", Map.of("field", "email")));
    Mockito.when(i18nService.translate(Mockito.any())).thenReturn("Translated message");

    ResponseEntity<Map<String, Object>> response = handler.handleApiException(exception);

    assertNotNull(response);
    assertEquals(400, response.getStatusCode().value());

    Map<String, Object> body = response.getBody();
    assertNotNull(body);
    assertEquals("Translated message", body.get("error"));
    assertEquals("error.key", body.get("errorKey"));
    assertEquals(Map.of("field", "email"), body.get("errorContext"));
    assertEquals(400, body.get("status"));
    assertNotNull(body.get("timestamp"));
  }

  @Test
  @DisplayName("Should include exception details in response body")
  void testHandleApiException_shouldIncludeDetails() {
    var exception = new ApiException(
        422,
        I18nMessage.of("error.validation"),
        Map.of("errors", Map.of("name", "required"))
    );
    Mockito.when(i18nService.translate(Mockito.any())).thenReturn("Validation failed");

    ResponseEntity<Map<String, Object>> response = handler.handleApiException(exception);

    Map<String, Object> body = response.getBody();
    assertNotNull(body);
    assertEquals(422, response.getStatusCode().value());
    assertEquals(Map.of("name", "required"), body.get("errors"));
  }

  @Test
  @DisplayName("Should not log when needToBeLogged is false")
  void testHandleApiException_shouldNotLogWhenDisabled() {
    var exception = new ApiException(401, I18nMessage.of("error.unauthorized"), false);
    Mockito.when(i18nService.translate(Mockito.any())).thenReturn("Unauthorized");

    handler.handleApiException(exception);

    assertTrue(logAppender.list.stream()
        .noneMatch(event -> event.getLevel() == Level.ERROR));
  }

  @Test
  @DisplayName("Should log error when needToBeLogged is true")
  void testHandleApiException_shouldLogWhenEnabled() {
    var exception = new ApiException(500, I18nMessage.of("error.internal"));
    Mockito.when(i18nService.translate(Mockito.any())).thenReturn("Internal server error");

    handler.handleApiException(exception);

    assertEquals(1, logAppender.list.stream()
        .filter(event -> event.getLevel() == Level.ERROR)
        .count());
    assertEquals("Internal server error", logAppender.list.getFirst().getMessage());
  }

  @Test
  @DisplayName("Should return 400 with field errors for validation exception")
  @SuppressWarnings("unchecked")
  void testHandleValidationException_shouldReturn400WithFieldErrors()
      throws NoSuchMethodException {
    var methodParam = new MethodParameter(
        AccountController.class.getMethod("create", UserPrincipal.class,
            AccountRecord.class), 0);
    var bindingResult = new BeanPropertyBindingResult(new Object(), "request");
    bindingResult.addError(new FieldError("request", "email", "must not be blank"));
    bindingResult.addError(new FieldError("request", "lastname", "must not be blank"));
    var exception = new MethodArgumentNotValidException(methodParam, bindingResult);

    ResponseEntity<Map<String, Object>> response = handler.handleValidationException(exception);

    assertNotNull(response);
    assertEquals(400, response.getStatusCode().value());
    Map<String, Object> body = response.getBody();
    assertNotNull(body);
    assertEquals("Validation failed", body.get("error"));
    assertEquals("error.validation", body.get("errorKey"));
    assertEquals(400, body.get("status"));
    assertNotNull(body.get("timestamp"));
    Map<String, String> errorContext = (Map<String, String>) body.get("errorContext");
    assertEquals("must not be blank", errorContext.get("email"));
    assertEquals("must not be blank", errorContext.get("lastname"));
  }

  @Test
  @DisplayName("Should return 413 when the upload exceeds the multipart limits")
  void testHandleMaxUploadSizeExceededException_shouldReturn413() {
    Mockito.when(i18nService.translate(Mockito.any())).thenReturn("Too large");

    ResponseEntity<Map<String, Object>> response =
        handler.handleMaxUploadSizeExceededException();

    assertNotNull(response);
    assertEquals(413, response.getStatusCode().value());
    Map<String, Object> body = response.getBody();
    assertNotNull(body);
    assertEquals("Too large", body.get("error"));
    assertEquals("error.upload.too_large", body.get("errorKey"));
    assertEquals(413, body.get("status"));
  }

  @Test
  @DisplayName("Should return 403 when a write matches no row")
  void testHandleObjectOptimisticLockingFailureException_shouldReturn403() {
    Mockito.when(i18nService.translate(Mockito.any())).thenReturn("Forbidden");

    ResponseEntity<Map<String, Object>> response =
        handler.handleObjectOptimisticLockingFailureException();

    assertNotNull(response);
    assertEquals(403, response.getStatusCode().value());
    Map<String, Object> body = response.getBody();
    assertNotNull(body);
    assertEquals("Forbidden", body.get("error"));
    assertEquals("error.access.denied", body.get("errorKey"));
    assertEquals(403, body.get("status"));
  }

  @Test
  @DisplayName("Should return 403 when an update matches no row")
  void testHandleJpaSystemException_shouldReturn403WhenUpdateMatchesNoRow() {
    Mockito.when(i18nService.translate(Mockito.any())).thenReturn("Forbidden");
    var exception = new JpaSystemException(new HibernateException(
        "The database returned no natively generated values : io.github.linagora.linid.im.api.persistence.model.Account"));

    ResponseEntity<Map<String, Object>> response = handler.handleJpaSystemException(exception);

    assertEquals(403, response.getStatusCode().value());
    Map<String, Object> body = response.getBody();
    assertNotNull(body);
    assertEquals("error.access.denied", body.get("errorKey"));
  }

  @Test
  @DisplayName("Should throw again any other JPA system exception")
  void testHandleJpaSystemException_shouldThrowAgainOtherErrors() {
    var exception = new JpaSystemException(new HibernateException("could not execute statement"));

    var thrown = assertThrows(JpaSystemException.class, () -> handler.handleJpaSystemException(exception));

    assertSame(exception, thrown);
  }

  @Test
  @DisplayName("Should return 403 and log a warning when a row-level security policy rejects a new row")
  void testHandleJpaSystemException_shouldReturn403WhenPrivilegeIsInsufficient() {
    Mockito.when(i18nService.translate(Mockito.any())).thenReturn("Forbidden");
    var exception = new JpaSystemException(new AuthException("could not execute statement", new SQLException(
        "ERROR: new row violates row-level security policy for table \"accounts\"", "42501")));

    ResponseEntity<Map<String, Object>> response = handler.handleJpaSystemException(exception);

    assertEquals(403, response.getStatusCode().value());
    Map<String, Object> body = response.getBody();
    assertNotNull(body);
    assertEquals("error.access.denied", body.get("errorKey"));
    assertEquals(1, logAppender.list.stream()
        .filter(event -> event.getLevel() == Level.WARN)
        .count());
  }
}
