package com.pandora.server.tests.EmployeeContractTest;

import com.pandora.server.requests.EmployeeContractDtos;
import com.pandora.server.repositories.EmployeeContractRepository.EmployeeContractRepository;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.EmployeeContract;
import com.pandora.server.schema.User;
import com.pandora.server.services.EmployeeContractExpiryReminderService;
import com.pandora.server.services.EmployeeContractModule.EmployeeContractExpiryReminderOperations;
import com.pandora.server.services.EmployeeContractModule.EmployeeContractExpiryReminderSender;
import com.pandora.server.services.shared.messaging.MessageDelivery;
import org.mockito.ArgumentCaptor;
import org.springframework.scheduling.TaskScheduler;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import com.pandora.server.schema.Role;
import com.pandora.server.services.EmployeeContractService;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.shared.BusinessDate;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
import org.apache.pdfbox.pdmodel.PDDocument;
import org.apache.pdfbox.pdmodel.PDPage;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.context.annotation.Primary;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;

import java.io.ByteArrayOutputStream;
import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.util.List;
import java.util.Set;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.mockito.Mockito.*;

/**
 * BusinessDate 业务午夜边界：同一 UTC 日期内跨过 +08:00 午夜时，页面、详情和
 * 到期提醒必须一起切换日期，不得依赖 UTC 日期或浏览器时区。
 */
@SpringBootTest(properties = {
        "pandora.employee-contract.upload-signing-key="
                + EmployeeContractHttpTest.SIGNING_KEY
})
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Transactional
@Import({ModuleTestConfiguration.class, EmployeeContractTestOss.Configuration.class,
        EmployeeContractBusinessDateTest.ClockConfiguration.class})
public class EmployeeContractBusinessDateTest {

    private static final AdjustableClock CLOCK =
            new AdjustableClock(Instant.parse("2026-11-27T15:59:30Z"));

    @TestConfiguration(proxyBeanMethods = false)
    static class ClockConfiguration {
        @Bean
        @Primary
        Clock employeeContractBusinessClock() {
            return CLOCK;
        }
    }

    @Autowired
    EmployeeContractService contracts;
    @Autowired
    BusinessDate businessDate;
    @Autowired
    ModuleTestConfiguration.TestUsers users;
    @Autowired
    TaskScheduler scheduler;
    @Autowired
    EmployeeContractExpiryReminderService reminderService;
    @Autowired
    EmployeeContractRepository contractRepository;
    @Autowired
    UserRepository userRepository;
    @MockitoBean
    MessageDelivery delivery;

    @Test
    void reminderPortalUsesControlledSchedulerInTestProfile() {
        var admin = users.create(Role.ADMIN);
        var employee = users.create(Role.EMPLOYEE);
        var today = businessDate.today();
        userRepository.findById(admin.id()).orElseThrow().setEmail("admin@example.com");
        contractRepository.save(new EmployeeContract(employee.id(), "digest-key", "DIGEST-60", "FIXED",
                today, today.plusDays(1), today.plusDays(60),
                new java.math.BigDecimal("12000.00")));
        when(delivery.sendEmail(anyString(), anyString(), anyString()))
                .thenReturn(new MessageDelivery.SendResult(MessageDelivery.Status.ACCEPTED, ""));
        reminderService.onAdminLogin(admin.id());
        var task = ArgumentCaptor.forClass(Runnable.class);
        verify(scheduler).schedule(task.capture(), eq(CLOCK.instant()));
        verifyNoInteractions(delivery);
        task.getValue().run();
        verify(delivery).sendEmail(eq("admin@example.com"), eq("Pandora 劳动合同到期提醒"),
                contains("DIGEST-60，" + today.plusDays(60) + " 到期，剩余 60 天"));
    }

    @Test
    void scheduledReminderDelegatesOnceWithAsiaShanghaiCron() throws Exception {
        Scheduled metadata = EmployeeContractExpiryReminderService.class
                .getMethod("scheduled").getAnnotation(Scheduled.class);
        assertEquals("0 0 9 * * *", metadata.cron());
        assertEquals("Asia/Shanghai", metadata.zone());
        var repository = mock(EmployeeContractRepository.class);
        var recipients = mock(UserRepository.class);
        when(recipients.findByPosition(Position.ADMIN)).thenReturn(List.of(new User("admin", "管理员", Position.ADMIN)));
        var dates = spy(businessDate);
        var operations = spy(new EmployeeContractExpiryReminderOperations(repository, recipients, dates,
                new EmployeeContractExpiryReminderSender(mock(MessageDelivery.class))));
        var service = new EmployeeContractExpiryReminderService(operations, scheduler, CLOCK);
        CLOCK.set(Instant.parse("2026-11-27T15:59:59Z"));
        for (int day : List.of(27, 28)) {
            var today = LocalDate.of(2026, 11, day);
            service.scheduled();
            verify(operations).runDaily();
            verify(dates).today();
            verify(repository).findByEndsOnIn(Set.of(today, today.plusDays(30), today.plusDays(60)));
            verifyNoMoreInteractions(repository);
            clearInvocations(operations, dates, repository);
            CLOCK.set(Instant.parse("2026-11-27T16:00:00Z"));
        }
    }

    private static byte[] pdf() throws Exception {
        try (PDDocument document = new PDDocument()) {
            document.addPage(new PDPage());
            ByteArrayOutputStream out = new ByteArrayOutputStream();
            document.save(out);
            return out.toByteArray();
        }
    }

    @Test
    @DisplayName("签订日期和时区不歧义")
    void businessMidnightControlsPageAndReminders() throws Exception {
        UserFact admin = users.create(Role.ADMIN);
        CLOCK.set(Instant.parse("2026-11-27T15:59:30Z"));
        EmployeeContractDtos.UploadReceipt upload = contracts.upload(admin, admin.id(),
                new MockMultipartFile("file", "midnight.pdf", "application/pdf", pdf()));
        EmployeeContractDtos.Item created = contracts.create(admin, admin.id(),
                new EmployeeContractDtos.CreateRequest("MIDNIGHT", "FIXED",
                        LocalDate.of(2026, 11, 1), LocalDate.of(2026, 11, 1),
                        LocalDate.of(2026, 11, 28), "12000", upload.uploadReceipt()));

        // UTC 仍是 11 月 27 日，但 +08:00 已是 11 月 27 日 23:59。
        assertEquals(LocalDate.of(2026, 11, 27), businessDate.today());
        EmployeeContractDtos.Page before = contracts.page(admin, admin.id(), 0, 10);
        assertEquals(LocalDate.of(2026, 11, 27), before.asOfDate());
        assertEquals("ACTIVE", before.items().get(0).status());
        assertEquals(1, before.items().get(0).daysRemaining());
        EmployeeContractDtos.ReminderResponse beforeReminders =
                contracts.reminders(admin, java.util.List.of(admin.id()));
        assertEquals(1, beforeReminders.items().get(0).daysRemaining());

        // 30 秒后跨过 +08:00 午夜；UTC 日期仍是 11 月 27 日。
        CLOCK.set(Instant.parse("2026-11-27T16:00:30Z"));
        assertEquals(LocalDate.of(2026, 11, 28), businessDate.today());
        EmployeeContractDtos.Page after = contracts.page(admin, admin.id(), 0, 10);
        assertEquals(LocalDate.of(2026, 11, 28), after.asOfDate());
        assertEquals("ACTIVE", after.items().get(0).status());
        assertEquals(0, after.items().get(0).daysRemaining());
        assertEquals(0, contracts.reminders(admin, java.util.List.of(admin.id()))
                .items().get(0).daysRemaining());

        // 结束当天过后（业务日 11 月 29 日）同一合同显示已到期。
        CLOCK.set(Instant.parse("2026-11-28T16:00:30Z"));
        assertEquals(LocalDate.of(2026, 11, 29), businessDate.today());
        assertEquals("EXPIRED", contracts.detail(admin, admin.id(), created.contractId()).status());
        assertNull(contracts.detail(admin, admin.id(), created.contractId()).daysRemaining());
        assertEquals(com.pandora.server.services.EmployeeContractModule.EmployeeContractReminderKind.EXPIRED,
                contracts.reminders(admin, java.util.List.of(admin.id())).items().get(0).kind());
    }

    /** 可推进时钟；不 sleep，不依赖 JVM 默认时区。 */
    static final class AdjustableClock extends Clock {
        private volatile Instant current;

        AdjustableClock(Instant current) {
            this.current = current;
        }

        void set(Instant instant) {
            this.current = instant;
        }

        @Override
        public ZoneId getZone() {
            return ZoneOffset.UTC;
        }

        @Override
        public Clock withZone(ZoneId zone) {
            AdjustableClock clock = new AdjustableClock(current);
            return new Clock() {
                @Override
                public ZoneId getZone() {
                    return zone;
                }

                @Override
                public Clock withZone(ZoneId next) {
                    return clock.withZone(next);
                }

                @Override
                public Instant instant() {
                    return clock.instant();
                }
            };
        }

        @Override
        public Instant instant() {
            return current;
        }
    }
}
