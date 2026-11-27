package com.pandora.server.tests.AdminAuditLogTest;

import com.pandora.server.tests.shared.ModuleTestConfiguration;
import com.pandora.server.tests.shared.TestDatabaseFixtures;

import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import com.pandora.server.repositories.AdminAuditLogRepository.BusinessAuditLogRepository;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.context.annotation.Primary;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.bean.override.mockito.MockitoSpyBean;
import org.springframework.test.web.servlet.MockMvc;

import java.time.Clock;
import java.time.Instant;
import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.Set;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.atomic.AtomicLong;

import static org.hamcrest.Matchers.hasSize;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.doCallRealMethod;
import static org.mockito.Mockito.doThrow;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;
import com.pandora.server.schema.Role;

/**
 * 统计 API：管理员窗口、列表筛选隔离、响应字段与非管理员拒绝。
 */
@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
@Import({ModuleTestConfiguration.class, AuditStatsApiTest.FixedClockConfig.class})
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
public class AuditStatsApiTest {

    @TestConfiguration(proxyBeanMethods = false)
    static class FixedClockConfig {
        @Bean @Primary
        Clock statsApiFixedClock() {
            return Clock.fixed(Instant.parse("2026-10-28T02:00:00Z"), ZoneOffset.UTC);
        }
    }

    @Autowired MockMvc mvc;
    @Autowired ModuleTestConfiguration.TestUsers users;
    @Autowired JdbcTemplate jdbc;
    @MockitoSpyBean BusinessAuditLogRepository repository;

    private final Set<Long> fixtureUsers = ConcurrentHashMap.newKeySet();
    private final AtomicLong targets = new AtomicLong(800_000);

    private void row(Instant at, long actorId, boolean success) {
        jdbc.update("insert into business_audit_log(occurred_at,actor_user_id,actor_name,"
                        + "actor_position,action_code,target_type,target_id,success,before_json) "
                        + "values(?,?,?,'管理员','TAG_CREATE','TAG',?,?,'{}')",
                LocalDateTime.ofInstant(at, ZoneOffset.UTC), actorId, "统计接口" + actorId,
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

    @Test void statsIgnoresListFiltersAndPage() throws Exception {
        var admin = users.create(com.pandora.server.schema.Role.ADMIN);
        fixtureUsers.add(admin.id());
        row(Instant.parse("2026-10-28T01:00:00Z"), admin.id(), false);
        row(Instant.parse("2026-10-27T01:00:00Z"), admin.id(), true);
        String auth = users.authorization(admin);

        mvc.perform(get("/api/audit-logs/stats").header("Authorization", auth))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.windowStart").value("2025-11-03"))
                .andExpect(jsonPath("$.data.windowEnd").value("2026-11-01"))
                .andExpect(jsonPath("$.data.asOf").value("2026-10-28"))
                .andExpect(jsonPath("$.data.total").value(2))
                .andExpect(jsonPath("$.data.succeeded").value(1))
                .andExpect(jsonPath("$.data.failed").value(1))
                .andExpect(jsonPath("$.data.days", hasSize(364)))
                .andExpect(jsonPath("$.data.days[358].date").value("2026-10-27"))
                .andExpect(jsonPath("$.data.days[358].success").value(1))
                .andExpect(jsonPath("$.data.days[358].failed").value(0))
                .andExpect(jsonPath("$.data.days[358].total").value(1))
                .andExpect(jsonPath("$.data.days[359].date").value("2026-10-28"))
                .andExpect(jsonPath("$.data.days[359].success").value(0))
                .andExpect(jsonPath("$.data.days[359].failed").value(1))
                .andExpect(jsonPath("$.data.days[359].total").value(1));

        mvc.perform(get("/api/audit-logs").header("Authorization", auth)
                        .param("start", "2026-10-01").param("end", "2026-10-31")
                        .param("success", "false").param("page", "0").param("size", "20"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.total").value(1))
                .andExpect(jsonPath("$.data.items", hasSize(1)))
                .andExpect(jsonPath("$.data.items[0].success").value(false));

        // 列表过滤后 total=1，但 52 周固定窗口仍为 total=2；两者不混用。
        mvc.perform(get("/api/audit-logs/stats").header("Authorization", auth))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.total").value(2))
                .andExpect(jsonPath("$.data.days[359].failed").value(1))
                .andExpect(jsonPath("$.data.days[359].total").value(1));
    }

    @Test void statsFailureIsNotZeroFilled() throws Exception {
        var admin = users.create(com.pandora.server.schema.Role.ADMIN);
        fixtureUsers.add(admin.id());
        doThrow(new IllegalStateException("aggregate down"))
                .when(repository).countDailyByBusinessDate(any(), any(), any());
        try {
            mvc.perform(get("/api/audit-logs/stats")
                            .header("Authorization", users.authorization(admin)))
                    .andExpect(status().isInternalServerError())
                    .andExpect(jsonPath("$.success").value(false))
                    .andExpect(jsonPath("$.error.code").value("INTERNAL_ERROR"))
                    .andExpect(jsonPath("$.data").isEmpty())
                    .andExpect(jsonPath("$.data.total").doesNotExist())
                    .andExpect(jsonPath("$.data.days").doesNotExist());
        } finally {
            doCallRealMethod().when(repository)
                    .countDailyByBusinessDate(any(), any(), any());
        }
    }

    @Test void statsRequiresAdminAndHidesTotals() throws Exception {
        var founder = users.create(com.pandora.server.schema.Role.FOUNDER);
        mvc.perform(get("/api/audit-logs/stats")
                        .header("Authorization", users.authorization(founder)))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.error.code").value("FORBIDDEN"))
                .andExpect(jsonPath("$.data").isEmpty());
    }
}
