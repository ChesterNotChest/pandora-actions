package com.pandora.server.tests.UserTest;



import com.pandora.server.tests.shared.MutableClock;
import com.pandora.server.services.UserModule.UserFacts;
import com.pandora.server.controller.AuditLogController;
import com.pandora.server.controller.GlobalExceptionHandler;
import com.pandora.server.services.UserModule.CurrentActorPort;
import com.pandora.server.services.UserModule.UserFactsPort;
import com.pandora.server.repositories.RolePermissionRepository.RolePermissionRepository;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.RolePermission;
import com.pandora.server.services.AuditLogService;
import com.pandora.server.services.UserModule.AuthMetrics;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.PermissionService;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.Duration;
import java.time.Instant;
import java.util.HexFormat;
import java.util.Optional;
import java.util.Set;

import static org.hamcrest.Matchers.everyItem;
import static org.hamcrest.Matchers.hasSize;
import static org.hamcrest.Matchers.is;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.mockito.Mockito.mock;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;

/** 认证指标查询 API：真实权限服务、固定时钟和真实控制器。 */
public class AuthMetricsApiTest {

    private static final Instant START = Instant.parse("2026-11-18T00:00:00Z");
    private static final UserFact ADMIN = new UserFact(1L, Role.ADMIN);
    private static final UserFact EMPLOYEE = new UserFact(2L, Role.EMPLOYEE);

    private final MutableClock clock = MutableClock.utc(START.toString());

    private AuthMetrics metrics() {
        AuthMetrics metrics = new AuthMetrics(clock, 100);
        metrics.record(AuthMetrics.Event.ATTEMPT, "198.51.100.1", "alice", null);
        clock.advance(Duration.ofSeconds(1));
        metrics.record(AuthMetrics.Event.FAILURE, "198.51.100.1", "alice", null);
        clock.advance(Duration.ofSeconds(1));
        metrics.record(AuthMetrics.Event.GUARD_TRIGGERED, "198.51.100.2", "bob", null);
        return metrics;
    }

    private MockMvc mvc(AuthMetrics metrics) {
        PermissionService permissions = new PermissionService(matrix(), actorPort(), userFacts());
        return MockMvcBuilders.standaloneSetup(
                        new AuditLogController(mock(AuditLogService.class), permissions, metrics))
                .setControllerAdvice(new GlobalExceptionHandler())
                .build();
    }

    @Test
    @DisplayName("管理员按时间与来源读取认证计数，响应不含凭据或来源明细")
    void adminQueriesAuthMetricsByTimeAndSource() throws Exception {
        MvcResult result = mvc(metrics()).perform(get("/api/audit-logs/auth-metrics")
                        .header("Authorization", "Bearer admin")
                        .param("from", START.toString())
                        .param("to", START.plusSeconds(3).toString())
                        .param("source", "198.51.100.1"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.counts.ATTEMPT").value(1))
                .andExpect(jsonPath("$.data.counts.FAILURE").value(1))
                .andExpect(jsonPath("$.data.counts.GUARD_TRIGGERED").value(0))
                .andExpect(jsonPath("$.data.counts.REJECTED").value(0))
                .andExpect(jsonPath("$.data.sampledEvents").value(2))
                .andExpect(jsonPath("$.data.droppedSinceStartup").value(0))
                .andExpect(jsonPath("$.data.truncated").value(false))
                .andExpect(jsonPath("$.data.*").value(hasSize(7)))
                .andExpect(jsonPath("$.data.counts.*").value(hasSize(9)))
                .andExpect(jsonPath("$.data.source").doesNotExist())
                .andExpect(jsonPath("$.data.sourceKey").doesNotExist())
                .andExpect(jsonPath("$.data.account").doesNotExist())
                .andExpect(jsonPath("$.data.token").doesNotExist())
                .andExpect(jsonPath("$.data.refreshToken").doesNotExist())
                .andExpect(jsonPath("$.data.password").doesNotExist())
                .andExpect(jsonPath("$.data.passwordHash").doesNotExist())
                .andExpect(jsonPath("$.data.hash").doesNotExist())
                .andExpect(jsonPath("$.data.initialPassword").doesNotExist())
                .andReturn();

        String body = result.getResponse().getContentAsString(StandardCharsets.UTF_8);
        assertFalse(body.contains("198.51.100.1"), "响应不能回显来源原值");
        assertFalse(body.contains("sourceKey"), "响应不能回显来源键字段");
        assertFalse(body.contains("h:"), "响应不能回显稳定来源键");
        assertFalse(body.contains("alice"), "响应不能回显账号");
        assertFalse(body.contains("bob"), "响应不能回显账号");
        assertFalse(body.contains("Bearer admin"), "响应不能回显访问凭据");
    }

    @Test
    @DisplayName("管理员用日志稳定来源键筛选，响应不回显键或原文")
    void adminFiltersByStableSourceKey() throws Exception {
        String key = sourceKey("198.51.100.1");
        MvcResult result = mvc(metrics()).perform(get("/api/audit-logs/auth-metrics")
                        .header("Authorization", "Bearer admin")
                        .param("from", START.toString())
                        .param("to", START.plusSeconds(3).toString())
                        .param("sourceKey", key))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.counts.ATTEMPT").value(1))
                .andExpect(jsonPath("$.data.counts.FAILURE").value(1))
                .andExpect(jsonPath("$.data.counts.GUARD_TRIGGERED").value(0))
                .andExpect(jsonPath("$.data.sampledEvents").value(2))
                .andReturn();

        String body = result.getResponse().getContentAsString(StandardCharsets.UTF_8);
        assertFalse(body.contains("198.51.100.1"), "响应不能回显来源原值");
        assertFalse(body.contains("h:"), "响应不能回显稳定来源键");
    }

    @Test
    @DisplayName("原始来源与稳定来源键同时提供时拒绝")
    void sourceAndSourceKeyAreMutuallyExclusive() throws Exception {
        mvc(metrics()).perform(get("/api/audit-logs/auth-metrics")
                        .header("Authorization", "Bearer admin")
                        .param("from", START.toString())
                        .param("to", START.plusSeconds(3).toString())
                        .param("source", "198.51.100.1")
                        .param("sourceKey", sourceKey("198.51.100.1")))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.sourceKey").isNotEmpty());
    }

    @Test
    @DisplayName("非法稳定来源键返回字段校验失败")
    void malformedSourceKeyReturnsFieldValidation() throws Exception {
        mvc(metrics()).perform(get("/api/audit-logs/auth-metrics")
                        .header("Authorization", "Bearer admin")
                        .param("from", START.toString())
                        .param("to", START.plusSeconds(3).toString())
                        .param("sourceKey", "h:not-a-key"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.sourceKey").isNotEmpty());
    }

    @Test
    @DisplayName("非管理员在解析畸形时间前被拒绝，不泄露字段错误")
    void nonAdminCannotReadAuthMetrics() throws Exception {
        mvc(metrics()).perform(get("/api/audit-logs/auth-metrics")
                        .header("Authorization", "Bearer employee")
                        .param("from", "not-an-instant")
                        .param("to", "also-bad"))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.error.code").value("FORBIDDEN"))
                .andExpect(jsonPath("$.error.fields.from").doesNotExist())
                .andExpect(jsonPath("$.error.fields.to").doesNotExist());
    }

    @Test
    @DisplayName("非管理员缺少时间参数时仍先返回 403，不泄露必填字段")
    void nonAdminMissingTimeParamsStillForbidden() throws Exception {
        mvc(metrics()).perform(get("/api/audit-logs/auth-metrics")
                        .header("Authorization", "Bearer employee"))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.error.code").value("FORBIDDEN"))
                .andExpect(jsonPath("$.error.fields.from").doesNotExist())
                .andExpect(jsonPath("$.error.fields.to").doesNotExist());
    }

    @Test
    @DisplayName("管理员缺少 from 时返回字段级校验失败")
    void adminMissingFromReturnsFieldValidation() throws Exception {
        mvc(metrics()).perform(get("/api/audit-logs/auth-metrics")
                        .header("Authorization", "Bearer admin")
                        .param("to", START.plusSeconds(1).toString()))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.from").isNotEmpty());
    }

    @Test
    @DisplayName("管理员非法时间格式返回字段级校验失败")
    void adminMalformedTimeReturnsFieldValidation() throws Exception {
        mvc(metrics()).perform(get("/api/audit-logs/auth-metrics")
                        .header("Authorization", "Bearer admin")
                        .param("from", "2026-02-30T00:00:00Z")
                        .param("to", START.plusSeconds(1).toString()))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.from").isNotEmpty());
    }

    @Test
    @DisplayName("空缓冲查询返回 null oldestRetainedAt 与全零计数")
    void emptyBufferReturnsNullOldestAndZeroCounts() throws Exception {
        mvc(new AuthMetrics(clock, 100)).perform(get("/api/audit-logs/auth-metrics")
                        .header("Authorization", "Bearer admin")
                        .param("from", START.toString())
                        .param("to", START.plusSeconds(1).toString()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.sampledEvents").value(0))
                .andExpect(jsonPath("$.data.droppedSinceStartup").value(0))
                .andExpect(jsonPath("$.data.oldestRetainedAt").isEmpty())
                .andExpect(jsonPath("$.data.truncated").value(false))
                .andExpect(jsonPath("$.data.counts.*").value(everyItem(is(0))));
    }

    @Test
    @DisplayName("非法时间范围返回校验失败")
    void invalidRangeReturnsValidationFailure() throws Exception {
        String instant = START.toString();
        mvc(metrics()).perform(get("/api/audit-logs/auth-metrics")
                        .header("Authorization", "Bearer admin")
                        .param("from", instant)
                        .param("to", instant))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.to").isNotEmpty());
    }

    private static String sourceKey(String source) throws Exception {
        MessageDigest digest = MessageDigest.getInstance("SHA-256");
        return "h:" + HexFormat.of().formatHex(
                digest.digest(source.getBytes(StandardCharsets.UTF_8)));
    }

    private static RolePermissionRepository matrix() {
        return new RolePermissionRepository() {
            @Override
            public Optional<RolePermission> findActive(Role role, String operation, String resource) {
                if (!"audt".equals(resource) || !"view".equals(operation)) {
                    return Optional.empty();
                }
                String entity = role == Role.ADMIN ? "mng:view:audt" : "stp:view:audt";
                return Optional.of(new RolePermission() {
                    @Override
                    public String getPermissionEntityName() {
                        return entity;
                    }
                });
            }

            @Override
            public int insertIfAbsent(String role, String entity, String operation, String resource) {
                return 0;
            }
        };
    }

    private static CurrentActorPort actorPort() {
        return authorization -> "Bearer admin".equals(authorization) ? ADMIN.id() : EMPLOYEE.id();
    }

    private static UserFactsPort userFacts() {
        return new UserFactsPort() {
            @Override
            public Optional<UserFact> find(long id) {
                if (id == ADMIN.id()) {
                    return Optional.of(ADMIN);
                }
                return id == EMPLOYEE.id() ? Optional.of(EMPLOYEE) : Optional.empty();
            }

            @Override
            public Set<Long> idsWithRoles(Set<Role> roles) {
                return Set.of();
            }
        };
    }
}
