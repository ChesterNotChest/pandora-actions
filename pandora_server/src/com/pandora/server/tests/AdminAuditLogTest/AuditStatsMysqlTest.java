package com.pandora.server.tests.AdminAuditLogTest;

import com.pandora.server.schema.AuditAction;

import com.pandora.server.tests.shared.ModuleTestConfiguration;
import com.pandora.server.tests.shared.TestDatabaseFixtures;

import com.pandora.server.repositories.AdminAuditLogRepository.BusinessAuditLogRepository;
import com.pandora.server.requests.AuditStatsResponse;
import com.pandora.server.schema.Role;
import com.pandora.server.services.AuditLogService;
import com.pandora.server.services.shared.BusinessException;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.context.annotation.Primary;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.bean.override.mockito.MockitoSpyBean;

import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.Set;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.atomic.AtomicLong;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.doThrow;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;

/**
 * 最近 52 周统计的真实 SQL：业务日窗口、跨 UTC 日界、半开边界、零填充与总量同源。
 */
@SpringBootTest
@ActiveProfiles("test")
@Import({ModuleTestConfiguration.class, AuditStatsMysqlTest.FixedClockConfig.class})
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
public class AuditStatsMysqlTest {

    @TestConfiguration(proxyBeanMethods = false)
    static class FixedClockConfig {
        @Bean @Primary
        Clock statsFixedClock() {
            return Clock.fixed(Instant.parse("2026-10-28T02:00:00Z"), ZoneOffset.UTC);
        }
    }

    @Autowired AuditLogService auditLogs;
    @Autowired ModuleTestConfiguration.TestUsers users;
    @Autowired JdbcTemplate jdbc;
    @MockitoSpyBean BusinessAuditLogRepository repository;

    private final Set<Long> fixtureUsers = ConcurrentHashMap.newKeySet();
    private final AtomicLong targets = new AtomicLong(700_000);

    private com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact admin() {
        var admin = users.create(Role.ADMIN);
        fixtureUsers.add(admin.id());
        return admin;
    }

    private void row(Instant at, long actorId, boolean success) {
        jdbc.update("insert into business_audit_log(occurred_at,actor_user_id,actor_name,"
                        + "actor_position,action_code,target_type,target_id,success,before_json) "
                        + "values(?,?,?,'管理员','TAG_CREATE','TAG',?,?,'{}')",
                LocalDateTime.ofInstant(at, ZoneOffset.UTC), actorId, "统计测试" + actorId,
                targets.incrementAndGet(), success);
    }

    @BeforeEach
    void clearAuditRows() {
        TestDatabaseFixtures.requireIsolatedDatabase(jdbc);
        jdbc.update("delete from business_audit_log");
    }

    @AfterEach
    void cleanup() {
        if (fixtureUsers.isEmpty()) {
            return;
        }
        TestDatabaseFixtures.requireIsolatedDatabase(jdbc);
        for (long id : fixtureUsers) {
            jdbc.update("delete from business_audit_log where actor_user_id=?", id);
        }
        fixtureUsers.clear();
    }

    @Test void windowIs52WeeksMondayToSundayIncludingCurrentWeek() {
        var admin = admin();
        AuditStatsResponse stats = auditLogs.stats(admin);
        assertEquals(LocalDate.of(2025, 11, 3), stats.windowStart());
        assertEquals(LocalDate.of(2026, 11, 1), stats.windowEnd());
        assertEquals(LocalDate.of(2026, 10, 28), stats.asOf());
        assertEquals(364, stats.days().size());
        assertEquals(LocalDate.of(2025, 11, 3), stats.days().get(0).date());
        assertEquals(LocalDate.of(2026, 11, 1), stats.days().get(363).date());
        assertTrue(stats.days().get(363).future());
        assertEquals(0, stats.total());
    }

    @Test void bucketsByBusinessDateAcrossUtcMidnight() {
        var admin = admin();
        row(Instant.parse("2026-08-16T16:30:00Z"), admin.id(), true);
        row(Instant.parse("2026-08-16T16:45:00Z"), admin.id(), false);
        AuditStatsResponse stats = auditLogs.stats(admin);
        AuditStatsResponse.AuditDayStat day = stats.days().stream()
                .filter(item -> item.date().equals(LocalDate.of(2026, 8, 17)))
                .findFirst().orElseThrow();
        assertEquals(1, day.success());
        assertEquals(1, day.failed());
        assertEquals(2, day.total());
        assertEquals(1, stats.succeeded());
        assertEquals(1, stats.failed());
    }

    @Test void zeroFillsAllDaysAndTotalsEqualDailySums() {
        var admin = admin();
        row(Instant.parse("2026-10-27T01:00:00Z"), admin.id(), true);
        row(Instant.parse("2026-10-28T01:00:00Z"), admin.id(), false);
        AuditStatsResponse stats = auditLogs.stats(admin);
        long sumSuccess = stats.days().stream().mapToLong(AuditStatsResponse.AuditDayStat::success).sum();
        long sumFailed = stats.days().stream().mapToLong(AuditStatsResponse.AuditDayStat::failed).sum();
        long sumTotal = stats.days().stream().mapToLong(AuditStatsResponse.AuditDayStat::total).sum();
        assertEquals(sumSuccess, stats.succeeded());
        assertEquals(sumFailed, stats.failed());
        assertEquals(sumTotal, stats.total());
        assertTrue(stats.days().stream().anyMatch(day -> day.total() == 0));
    }

    @Test void windowBoundaryUsesBusinessTimeInclusiveExclusive() {
        var admin = admin();
        row(Instant.parse("2025-11-02T16:00:00Z"), admin.id(), true); // 2025-11-03 00:00 +08
        row(Instant.parse("2026-11-01T16:00:00Z"), admin.id(), true); // windowEnd+1
        AuditStatsResponse stats = auditLogs.stats(admin);
        assertEquals(1, stats.total());
        assertEquals(1, stats.days().get(0).success());
    }

    @Test void statsFailureIsNotZeroFilled() {
        var admin = admin();
        doThrow(new IllegalStateException("aggregate down"))
                .when(repository).countDailyByBusinessDate(any(), any(), any());
        try {
            assertThrows(RuntimeException.class, () -> auditLogs.stats(admin));
        } finally {
            org.mockito.Mockito.doCallRealMethod()
                    .when(repository).countDailyByBusinessDate(any(), any(), any());
        }
    }

    @Test void statsRequiresAdminAndHidesTotals() {
        var founder = users.create(Role.FOUNDER);
        BusinessException failure = assertThrows(BusinessException.class,
                () -> auditLogs.stats(founder));
        assertEquals(403, failure.status());
        assertEquals("FORBIDDEN", failure.code());
    }
}
