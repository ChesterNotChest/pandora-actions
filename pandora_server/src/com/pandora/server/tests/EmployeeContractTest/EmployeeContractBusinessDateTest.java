package com.pandora.server.tests.EmployeeContractTest;

import com.pandora.server.requests.EmployeeContractDtos;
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

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;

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
                        LocalDate.of(2026, 11, 28), upload.uploadReceipt()));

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
