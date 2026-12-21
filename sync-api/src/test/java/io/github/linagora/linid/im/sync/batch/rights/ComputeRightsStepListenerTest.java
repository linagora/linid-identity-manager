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

package io.github.linagora.linid.im.sync.batch.rights;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;

import ch.qos.logback.classic.Level;
import ch.qos.logback.classic.Logger;
import ch.qos.logback.classic.spi.ILoggingEvent;
import ch.qos.logback.core.read.ListAppender;
import io.github.linagora.linid.im.sync.exception.RightsComputationException;
import io.github.linagora.linid.im.sync.persistence.model.AccountComputedRightView;
import io.github.linagora.linid.im.sync.service.AccountLockService;
import io.github.linagora.linid.im.sync.service.AlertService;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.slf4j.LoggerFactory;
import org.springframework.batch.core.step.StepExecution;
import org.springframework.batch.infrastructure.item.Chunk;
import org.springframework.batch.test.MetaDataInstanceFactory;

@DisplayName("Test class: ComputeRightsStepListener")
class ComputeRightsStepListenerTest {

    private final Logger alertLogger = (Logger) LoggerFactory.getLogger(AlertService.class);

    private final Logger listenerLogger = (Logger) LoggerFactory.getLogger(ComputeRightsStepListener.class);

    private final AccountLockService accountLockService = mock(AccountLockService.class);

    private final ComputeRightsStepListener listener = new ComputeRightsStepListener(accountLockService);

    private ListAppender<ILoggingEvent> alertAppender;

    private ListAppender<ILoggingEvent> listenerAppender;

    private StepExecution stepExecution;

    @BeforeEach
    void setUp() {
        stepExecution = MetaDataInstanceFactory.createStepExecution(
            MetaDataInstanceFactory.createJobExecution(42L), "allPairsComputeRightsStep", 7L);
        alertAppender = new ListAppender<>();
        alertAppender.start();
        alertLogger.addAppender(alertAppender);
        listenerAppender = new ListAppender<>();
        listenerAppender.start();
        listenerLogger.addAppender(listenerAppender);
    }

    @AfterEach
    void tearDown() {
        alertLogger.detachAppender(alertAppender);
        listenerLogger.detachAppender(listenerAppender);
    }

    @Test
    @DisplayName("beforeChunk should take the locks of the accounts of the pairs of the chunk")
    void testBeforeChunk() {
        var jdoe = UUID.fromString("00000000-0000-4000-8000-000000000001");
        var asmith = UUID.fromString("00000000-0000-4000-8000-000000000002");
        var app = UUID.fromString("00000000-0000-4000-8000-0000000000a1");
        var otherApp = UUID.fromString("00000000-0000-4000-8000-0000000000a2");

        listener.beforeChunk(new Chunk<>(pair(jdoe, app), pair(jdoe, otherApp), pair(asmith, app)));

        verify(accountLockService).lockAccounts(List.of(jdoe, jdoe, asmith));
    }

    @Test
    @DisplayName("onSkipInProcess should log the pairError alert of the pair, with the message of its root cause and "
        + "without its stack trace")
    void testOnSkipInProcess() {
        var pair = new AccountComputedRightView(UUID.fromString("00000000-0000-4000-8000-000000000001"), "jdoe",
            UUID.fromString("00000000-0000-4000-8000-0000000000a1"), "APP", "{}", List.of(), Map.of(),
            "payload-checksum", "script-checksum", "claims-template-checksum", true);

        listener.onSkipInProcess(pair, new RightsComputationException("Unable to compute the rights of the pair",
            new IllegalStateException("Unclosed tag")));

        assertEquals(1, alertAppender.list.size());
        var alert = alertAppender.list.getFirst();
        assertEquals(Level.WARN, alert.getLevel());
        assertEquals("Pair in error, nothing written — account=jdoe, application=APP, "
            + "cause=IllegalStateException: Unclosed tag", alert.getFormattedMessage());
        assertNull(alert.getThrowableProxy());
    }

    @Test
    @DisplayName("afterStep should log the number of pairs written, skipped in error and filtered out as discarded, "
        + "leaving the exit status unchanged")
    void testAfterStep() {
        stepExecution.setWriteCount(5);
        stepExecution.setProcessSkipCount(2);
        stepExecution.setFilterCount(1);

        assertNull(listener.afterStep(stepExecution));

        assertEquals(1, listenerAppender.list.size());
        assertEquals(Level.INFO, listenerAppender.list.getFirst().getLevel());
        assertEquals("Rights computation of step allPairsComputeRightsStep: 5 written, 2 in error, 1 discarded",
            listenerAppender.list.getFirst().getFormattedMessage());
    }

    private static AccountComputedRightView pair(final UUID accountId, final UUID applicationId) {
        var pair = new AccountComputedRightView();
        pair.setAccountId(accountId);
        pair.setApplicationId(applicationId);
        return pair;
    }
}
