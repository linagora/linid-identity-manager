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

import io.github.linagora.linid.im.corelib.exception.ApiException;
import io.github.linagora.linid.im.corelib.i18n.I18nMessage;
import io.github.linagora.linid.im.corelib.i18n.I18nService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import java.sql.SQLException;
import org.hibernate.HibernateException;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.orm.ObjectOptimisticLockingFailureException;
import org.springframework.orm.jpa.JpaSystemException;
import org.springframework.web.bind.MethodArgumentNotValidException;
import org.springframework.web.method.annotation.HandlerMethodValidationException;
import org.springframework.web.bind.annotation.ControllerAdvice;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.multipart.MaxUploadSizeExceededException;

import java.time.Instant;
import java.util.LinkedHashMap;
import java.util.Map;

/**
 * Global exception handler for API-specific errors.
 *
 * <p>This controller advice intercepts all {@link ApiException} instances thrown within the
 * application and returns a standardized error response containing:
 * <ul>
 *   <li>Translated error message</li>
 *   <li>Error key and context</li>
 *   <li>HTTP status code</li>
 *   <li>Timestamp</li>
 *   <li>Additional error details (if any)</li>
 * </ul>
 *
 * <p>This class relies on {@link I18nService} to translate error messages based on locale.
 */
@Slf4j
@ControllerAdvice
@RequiredArgsConstructor
public class GlobalExceptionHandler {

    /**
     * Start of the message of Hibernate when an update matches no row: the database then returns none of the values
     * it generates, such as {@code update_date}.
     */
    private static final String NO_GENERATED_VALUES = "The database returned no natively generated values";

    /**
     * PostgreSQL SQLState of an insufficient privilege, raised among others when a Row-Level Security policy rejects
     * a new row.
     */
    private static final String INSUFFICIENT_PRIVILEGE = "42501";

    /**
     * Service for translating internationalized messages from internal error keys.
     */
    private final I18nService i18nService;

    /**
     * Handles all {@link ApiException} instances thrown within the application.
     *
     * <p>Generates a standardized error response containing the translated error message,
     * error key, context, HTTP status code, timestamp, and any additional details.
     *
     * <p>If the exception is marked to be logged, it will be logged as an error with the translated message.
     *
     * @param exception the {@link ApiException} to handle
     * @return a {@link ResponseEntity} containing the structured error body and status
     */
    @ExceptionHandler(ApiException.class)
    public ResponseEntity<Map<String, Object>> handleApiException(final ApiException exception) {
        String message = i18nService.translate(exception.getError());

        Map<String, Object> body = new LinkedHashMap<>();
        body.put("error", message);
        body.put("errorKey", exception.getError().key());
        body.put("errorContext", exception.getError().context());
        body.put("status", exception.getStatusCode());
        body.put("timestamp", Instant.now().toEpochMilli());
        body.putAll(exception.getDetails());

        if (exception.isNeedToBeLogged()) {
            log.error(message, exception);
        }

        return ResponseEntity.status(exception.getStatusCode()).body(body);
    }

    /**
     * Handles validation errors thrown when request body fails {@code @Valid} constraints.
     *
     * <p>Returns a structured response with field-level error messages.
     *
     * @param exception the validation exception
     * @return a {@link ResponseEntity} containing field errors and HTTP 400 status
     */
    @ExceptionHandler(MethodArgumentNotValidException.class)
    public ResponseEntity<Map<String, Object>> handleValidationException(
        final MethodArgumentNotValidException exception) {
        Map<String, String> fieldErrors = new LinkedHashMap<>();
        exception.getBindingResult().getFieldErrors()
            .forEach(error -> fieldErrors.put(error.getField(), error.getDefaultMessage()));

        Map<String, Object> body = new LinkedHashMap<>();
        body.put("error", "Validation failed");
        body.put("errorKey", "error.validation");
        body.put("errorContext", fieldErrors);
        body.put("status", HttpStatus.BAD_REQUEST.value());
        body.put("timestamp", Instant.now().toEpochMilli());

        return ResponseEntity.badRequest().body(body);
    }

    /**
     * Handles validation errors thrown when method parameters fail constraint validation, such as element constraints
     * on a {@code List} request body.
     *
     * <p>Returns the same structured response as {@link #handleValidationException}.
     *
     * @param exception the method validation exception
     * @return a {@link ResponseEntity} containing parameter-level error messages and HTTP 400 status
     */
    @ExceptionHandler(HandlerMethodValidationException.class)
    public ResponseEntity<Map<String, Object>> handleHandlerMethodValidationException(
        final HandlerMethodValidationException exception) {
        Map<String, String> fieldErrors = new LinkedHashMap<>();
        exception.getParameterValidationResults().forEach(result -> {
            var key = result.getMethodParameter().getParameterName();
            if (result.getContainerIndex() != null) {
                key = key + "[" + result.getContainerIndex() + "]";
            }

            final var fieldKey = key;
            result.getResolvableErrors().forEach(error -> fieldErrors.put(fieldKey, error.getDefaultMessage()));
        });

        Map<String, Object> body = new LinkedHashMap<>();
        body.put("error", "Validation failed");
        body.put("errorKey", "error.validation");
        body.put("errorContext", fieldErrors);
        body.put("status", HttpStatus.BAD_REQUEST.value());
        body.put("timestamp", Instant.now().toEpochMilli());

        return ResponseEntity.badRequest().body(body);
    }

    /**
     * Handles uploads rejected by the servlet container because they exceed the configured multipart limits,
     * before any controller runs.
     *
     * <p>Returns the same structured response as {@link #handleApiException} with HTTP 413 status.
     *
     * @return a {@link ResponseEntity} containing the structured error body and HTTP 413 status
     */
    @ExceptionHandler(MaxUploadSizeExceededException.class)
    public ResponseEntity<Map<String, Object>> handleMaxUploadSizeExceededException() {
        return handleApiException(new ApiException(HttpStatus.CONTENT_TOO_LARGE.value(),
            I18nMessage.of("error.upload.too_large")));
    }

    /**
     * Handles the writes that match no row: a Row-Level Security policy forbids the caller to change the row they
     * read, or a concurrent request deleted or changed it after it was read.
     *
     * <p>Returns the same structured response as {@link #handleApiException} with HTTP 403 status.</p>
     *
     * @return a {@link ResponseEntity} containing the structured error body and HTTP 403 status
     */
    @ExceptionHandler(ObjectOptimisticLockingFailureException.class)
    public ResponseEntity<Map<String, Object>> handleObjectOptimisticLockingFailureException() {
        return handleApiException(new ApiException(HttpStatus.FORBIDDEN.value(),
            I18nMessage.of("error.access.denied")));
    }

    /**
     * Handles the writes that the database refuses through a generic exception of Hibernate:
     * <ul>
     *   <li>an update that matches no row, for the same reasons as {@link
     *   #handleObjectOptimisticLockingFailureException}: Hibernate then reads none of the values generated by the
     *   database, and reports it instead of an optimistic lock failure;</li>
     *   <li>a write refused for lack of privilege, such as a new row that a Row-Level Security policy rejects: an
     *   account created by a caller who may not create accounts. The refusal is logged as a warning, because the same
     *   SQLState also reveals a missing grant of the database user.</li>
     * </ul>
     *
     * <p>Any other error is thrown again, to keep its default answer.</p>
     *
     * @param exception the JPA exception
     * @return a {@link ResponseEntity} containing the structured error body and HTTP 403 status
     */
    @ExceptionHandler(JpaSystemException.class)
    public ResponseEntity<Map<String, Object>> handleJpaSystemException(final JpaSystemException exception) {
        if (exception.getCause() instanceof HibernateException cause && cause.getMessage() != null
            && cause.getMessage().startsWith(NO_GENERATED_VALUES)) {
            return handleObjectOptimisticLockingFailureException();
        }

        if (exception.getMostSpecificCause() instanceof SQLException cause
            && INSUFFICIENT_PRIVILEGE.equals(cause.getSQLState())) {
            log.warn("Write refused by the database: {}", cause.getMessage());
            return handleObjectOptimisticLockingFailureException();
        }

        throw exception;
    }
}
