package com.pandora.server.tests.EmployeeContractTest;

import com.pandora.server.repositories.EmployeeContractRepository.EmployeeContractRepository;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.schema.AccountStatus;
import com.pandora.server.schema.EmployeeContract;
import com.pandora.server.schema.Position;
import com.pandora.server.services.EmployeeContractModule.EmployeeContractExpiryReminderOperations;
import com.pandora.server.services.EmployeeContractModule.EmployeeContractExpiryReminderSender;
import com.pandora.server.services.EmployeeContractModule.EmployeeContractExpiryReminderSender.Reminder;
import com.pandora.server.services.shared.messaging.MessageDelivery;
import com.pandora.server.services.shared.messaging.MessageDelivery.SendResult;
import com.pandora.server.services.shared.messaging.MessageDelivery.Status;
import com.pandora.server.tests.UserTest.InMemoryUserRepository;
import com.pandora.server.tests.shared.EntityIds;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.EnumSource;
import org.mockito.ArgumentCaptor;
import org.slf4j.LoggerFactory;
import com.pandora.server.schema.User;
import com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder;
import com.pandora.server.services.EmployeeContractModule.EmployeeContractAttachments;
import com.pandora.server.services.EmployeeContractModule.EmployeeContractOperations;
import com.pandora.server.services.EmployeeContractModule.EmployeeContractReminderKind;
import com.pandora.server.services.UserModule.UserLifecycleLockPort;
import com.pandora.server.services.shared.BusinessDate;
import org.junit.jupiter.api.Test;
import java.time.Clock;
import java.time.Instant;
import java.time.ZoneOffset;
import java.time.LocalDate;
import java.util.List;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

class EmployeeContractReminderBatchTest {
    static final LocalDate TODAY = LocalDate.of(2026, 12, 4);
    private static final String PHONE = "13800000001";
    private static final String EMAIL = "admin@example.com";
    private static final String SUBJECT = "Pandora 劳动合同到期提醒";
    private static final List<Reminder> ITEMS = List.of(
            new Reminder(8L, 7L, "李明", "HT-8", TODAY, 0),
            new Reminder(3L, 9L, "张华", "HT-3", TODAY.plusDays(30), 30));
    private static final String DIGEST = """
            Pandora 劳动合同到期提醒（2026-12-04），共 2 份
            李明，合同 HT-8，2026-12-04 到期，剩余 0 天
            张华，合同 HT-3，2027-01-03 到期，剩余 30 天""";

    static class Batch {
        final EmployeeContractRepository contracts = mock(EmployeeContractRepository.class);
        final InMemoryUserRepository users = spy(new InMemoryUserRepository());
        final MessageDelivery delivery = mock(MessageDelivery.class);
        final EmployeeContractExpiryReminderOperations operations = new EmployeeContractExpiryReminderOperations(
                contracts, users, new BusinessDate(Clock.fixed(TODAY.atStartOfDay().toInstant(ZoneOffset.UTC),
                ZoneOffset.UTC), "+08:00"), new EmployeeContractExpiryReminderSender(delivery));
        final User admin = admin(PHONE, EMAIL);
        final User employee = users.save(new User("li", "李明", Position.STAFF));

        Batch() {
            var accepted = new SendResult(Status.ACCEPTED, "");
            when(delivery.sendSms(anyString(), anyString())).thenReturn(accepted);
            when(delivery.sendEmail(anyString(), anyString(), anyString())).thenReturn(accepted);
            candidates(contract(8, employee, 0));
        }

        User admin(String phone, String email) {
            var user = new User("admin", "管理员", Position.ADMIN);
            user.setPhone(phone);
            user.setEmail(email);
            return users.save(user);
        }

        void candidates(EmployeeContract... rows) {
            when(contracts.findByEndsOnIn(anyCollection())).thenReturn(List.of(rows));
        }

        String dailyText() {
            operations.runDaily();
            var text = ArgumentCaptor.forClass(String.class);
            verify(delivery).sendSms(eq(PHONE), text.capture());
            verify(delivery).sendEmail(EMAIL, SUBJECT, text.getValue());
            verifyNoMoreInteractions(delivery);
            return text.getValue();
        }
    }

    static EmployeeContract contract(long id, User user, int days) {
        var row = new EmployeeContract(user.getId(), "key", "HT-" + id, "FIXED",
                TODAY.minusMonths(1), TODAY.minusMonths(1), TODAY.plusDays(days),
                new java.math.BigDecimal("12000.00"));
        EntityIds.assign(row, "id", id);
        return row;
    }

    @Test void adminExpiryReminderExcludesDepartedEmployeeAndDisabledContract() {
        var batch = new Batch();
        var departed = batch.users.save(new User("left", "已离职", Position.STAFF));
        departed.setStatus(AccountStatus.DISABLED);
        var missing = new User("missing", "缺失", Position.STAFF);
        EntityIds.assign(missing, "id", 404L);
        var disabled = contract(1, batch.employee, 0);
        disabled.disable(Instant.EPOCH);
        var indefinite = contract(2, batch.employee, 30);
        EntityIds.assign(indefinite, "termType", "INDEFINITE");
        var noEnd = contract(3, batch.employee, 0);
        EntityIds.assign(noEnd, "endsOn", null);
        batch.candidates(disabled, indefinite, noEnd, contract(4, departed, 30),
                contract(5, missing, 60), contract(6, batch.employee, 0));
        assertEquals(List.of("李明，合同 HT-6，2026-12-04 到期，剩余 0 天"),
                batch.dailyText().lines().skip(1).toList());
    }

    @Test void adminExpiryReminderDoesNotSuppressFutureOrRenewedContracts() {
        var batch = new Batch();
        var renewal = contract(2, batch.employee, 60);
        EntityIds.assign(renewal, "startsOn", TODAY.plusDays(1));
        batch.candidates(renewal, contract(1, batch.employee, 0));
        var digest = batch.dailyText();
        assertTrue(digest.contains("HT-1"));
        assertTrue(digest.contains("HT-2"));
    }

    @Test void employeeNamesBatchReadFromCandidateUserIds() {
        var batch = new Batch();
        var other = batch.users.save(new User("other", "离职", Position.STAFF));
        other.setStatus(AccountStatus.DISABLED);
        batch.candidates(contract(1, batch.employee, 0), contract(2, batch.employee, 30), contract(3, other, 60));
        batch.employee.setRealName("当前姓名");
        var digest = batch.dailyText();
        assertEquals(2, digest.lines().filter(line -> line.startsWith("当前姓名")).count());
        assertFalse(digest.contains("离职"));
        verify(batch.users).findByIdInAndStatus(List.of(batch.employee.getId(), other.getId()), AccountStatus.ENABLED);
        verify(batch.users, times(1)).findByIdInAndStatus(anyCollection(), any());
        verify(batch.users, never()).findById(anyLong());
    }

    @Test void multipleContractsProduceOneDigestPerChannel() {
        var batch = new Batch();
        var other = batch.users.save(new User("zhang", "张华", Position.STAFF));
        batch.candidates(contract(5, batch.employee, 30), contract(1, other, 60),
                contract(8, batch.employee, 0), contract(3, other, 30));
        assertEquals("""
                Pandora 劳动合同到期提醒（2026-12-04），共 4 份
                李明，合同 HT-8，2026-12-04 到期，剩余 0 天
                张华，合同 HT-3，2027-01-03 到期，剩余 30 天
                李明，合同 HT-5，2027-01-03 到期，剩余 30 天
                张华，合同 HT-1，2027-02-02 到期，剩余 60 天""", batch.dailyText());
    }

    @Test void emptyContractDigestDoesNotSend() {
        var batch = new Batch();
        batch.candidates();
        batch.operations.runDaily();
        verify(batch.users, never()).findByIdInAndStatus(anyCollection(), any());
        batch.candidates(contract(1, batch.employee, 30));
        batch.employee.setStatus(AccountStatus.DISABLED);
        batch.operations.runForAdmin(batch.admin.getId());
        verifyNoInteractions(batch.delivery);
    }

    @Test void dailyAndLoginRecipientsUseCurrentAdminContacts() {
        var batch = new Batch();
        var founder = batch.admin("111", "founder@example.com");
        founder.setPosition(Position.FOUNDER);
        var departed = batch.admin("222", "former@example.com");
        departed.setStatus(AccountStatus.DISABLED);
        var digest = batch.dailyText();
        verify(batch.users).findByPosition(Position.ADMIN);
        batch.admin("333", "other@example.com");
        batch.admin.setPhone("13900000002");
        batch.admin.setEmail("current@example.com");
        batch.operations.runForAdmin(batch.admin.getId());
        verify(batch.delivery).sendSms("13900000002", digest);
        verify(batch.delivery).sendEmail("current@example.com", SUBJECT, digest);
        for (long id : List.of(founder.getId(), departed.getId(), batch.employee.getId(), 404L)) {
            batch.operations.runForAdmin(id);
        }
        verifyNoMoreInteractions(batch.delivery);
    }

    @ParameterizedTest @EnumSource(Status.class)
    void smsSenderBuildsDigestAndForwardsPublicResult(Status status) {
        var delivery = mock(MessageDelivery.class);
        var result = new SendResult(status, "provider");
        when(delivery.sendSms(PHONE, DIGEST)).thenReturn(result);
        assertSame(result, new EmployeeContractExpiryReminderSender(delivery).sendSms(TODAY, ITEMS, PHONE));
        verify(delivery).sendSms(PHONE, DIGEST);
        verifyNoMoreInteractions(delivery);
    }

    @ParameterizedTest @EnumSource(Status.class)
    void emailSenderBuildsDigestAndForwardsPublicResult(Status status) {
        var delivery = mock(MessageDelivery.class);
        var result = new SendResult(status, "provider");
        when(delivery.sendEmail(EMAIL, SUBJECT, DIGEST)).thenReturn(result);
        assertSame(result, new EmployeeContractExpiryReminderSender(delivery).sendEmail(TODAY, ITEMS, EMAIL));
        verify(delivery).sendEmail(EMAIL, SUBJECT, DIGEST);
        verifyNoMoreInteractions(delivery);
    }

    @Test void digestCallsBothAvailableChannelsOnce() {
        var batch = new Batch();
        batch.candidates(contract(8, batch.employee, 0), contract(3, batch.employee, 30));
        assertEquals(DIGEST.replace("张华", "李明"), batch.dailyText());
    }

    @Test void digestSkipsMissingChannelContact() {
        var batch = new Batch();
        batch.admin.setEmail("  ");
        batch.admin(null, EMAIL);
        batch.operations.runDaily();
        verify(batch.delivery).sendSms(eq(PHONE), anyString());
        verify(batch.delivery).sendEmail(eq(EMAIL), eq(SUBJECT), anyString());
        verifyNoMoreInteractions(batch.delivery);
    }

    @Test void digestNoContactsCallsNoSender() {
        var batch = new Batch();
        batch.admin.setPhone(" ");
        batch.admin.setEmail(null);
        batch.admin(null, "\t");
        batch.operations.runDaily();
        verifyNoInteractions(batch.delivery);
    }

    @Test void failedDigestChannelDoesNotBlockRemainingTargets() {
        var batch = new Batch();
        var second = batch.admin("13900000002", "second@example.com");
        doReturn(List.of(batch.admin, second)).when(batch.users).findByPosition(Position.ADMIN);
        when(batch.delivery.sendSms(eq(PHONE), anyString())).thenReturn(new SendResult(Status.FAILED, PHONE));
        when(batch.delivery.sendEmail(eq(EMAIL), anyString(), anyString())).thenThrow(new IllegalStateException(EMAIL));
        var logger = (ch.qos.logback.classic.Logger) LoggerFactory.getLogger(EmployeeContractExpiryReminderOperations.class);
        var events = new ch.qos.logback.core.read.ListAppender<ch.qos.logback.classic.spi.ILoggingEvent>();
        events.start();
        logger.addAppender(events);
        try {
            batch.operations.runDaily();
        } finally {
            logger.detachAppender(events);
            events.stop();
        }
        verify(batch.delivery).sendSms(eq(PHONE), anyString());
        verify(batch.delivery).sendEmail(eq(EMAIL), eq(SUBJECT), anyString());
        verify(batch.delivery).sendSms(eq(second.getPhone()), anyString());
        verify(batch.delivery).sendEmail(eq(second.getEmail()), eq(SUBJECT), anyString());
        verifyNoMoreInteractions(batch.delivery);
        var messages = events.list.stream().map(event -> event.getFormattedMessage()).toList();
        assertEquals(2, messages.stream().filter(line -> line.contains("result=FAILED")).count());
        assertTrue(messages.stream().noneMatch(line -> line.contains(PHONE) || line.contains(EMAIL)));
    }

    @Test void dailyAndEachLoginRunIndependentDigests() {
        var batch = new Batch();
        batch.operations.runDaily();
        batch.operations.runForAdmin(batch.admin.getId());
        batch.candidates(contract(9, batch.employee, 60));
        batch.operations.runForAdmin(batch.admin.getId());
        var sms = ArgumentCaptor.forClass(String.class);
        var email = ArgumentCaptor.forClass(String.class);
        verify(batch.delivery, times(3)).sendSms(eq(PHONE), sms.capture());
        verify(batch.delivery, times(3)).sendEmail(eq(EMAIL), eq(SUBJECT), email.capture());
        verify(batch.contracts, times(3)).findByEndsOnIn(anyCollection());
        assertEquals(sms.getAllValues(), email.getAllValues());
        assertEquals(sms.getAllValues().get(0), sms.getAllValues().get(1));
        assertTrue(sms.getAllValues().get(0).contains("HT-8"));
        assertTrue(sms.getValue().contains("HT-9"));
        assertFalse(sms.getValue().contains("HT-8"));
    }

    @Test void filtersActiveUsersBeforeSingleContractQuery() {
        var contracts = mock(EmployeeContractRepository.class);
        var users = mock(UserRepository.class);
        var dates = mock(BusinessDate.class);
        var active = mock(User.class);
        when(active.getId()).thenReturn(7L);
        when(dates.today()).thenReturn(LocalDate.of(2026, 12, 4));
        when(users.findByIdInAndStatus(List.of(7L, 8L, 404L), AccountStatus.ENABLED)).thenReturn(List.of(active));
        when(contracts.findByUserIdIn(List.of(7L))).thenReturn(List.of());
        var operations = new EmployeeContractOperations(contracts, users, mock(UserLifecycleLockPort.class), dates,
                mock(EmployeeContractAttachments.class), mock(AdminAuditRecorder.class), Clock.systemUTC());
        var result = operations.reminders(List.of(7L, 8L, 404L, 7L, 0L));
        assertEquals(1, result.items().size());
        assertEquals(7L, result.items().get(0).userId());
        assertEquals(EmployeeContractReminderKind.NO_CONTRACT, result.items().get(0).kind());
        verify(users, times(1)).findByIdInAndStatus(anyList(), eq(AccountStatus.ENABLED));
        verify(contracts, times(1)).findByUserIdIn(List.of(7L));
    }
}
