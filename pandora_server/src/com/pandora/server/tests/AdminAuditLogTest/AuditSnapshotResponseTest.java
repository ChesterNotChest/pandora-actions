package com.pandora.server.tests.AdminAuditLogTest;

import com.pandora.server.controller.AuditLogController;
import com.pandora.server.requests.AuditLogItem;
import com.pandora.server.requests.PageResult;
import com.pandora.server.schema.AuditAction;
import com.pandora.server.schema.AuditTargetType;
import com.pandora.server.schema.Role;
import com.pandora.server.services.AuditLogService;
import com.pandora.server.services.UserModule.AuthMetrics;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.PermissionService;
import org.junit.jupiter.api.Test;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;

import java.time.Instant;
import java.util.List;
import java.util.Map;

import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;

public class AuditSnapshotResponseTest {
    @Test
    void pageContainsStableIdsResultsAndSeparateSnapshotFlags() throws Exception {
        var actor = new UserFact(7, Role.ADMIN);
        var permissions = mock(PermissionService.class);
        var logs = mock(AuditLogService.class);
        when(permissions.currentActor("Bearer test")).thenReturn(actor);
        AuditLogItem success = new AuditLogItem(11L, Instant.EPOCH, 7, "管理员", "管理员",
                AuditAction.TASK_UPDATE, AuditTargetType.TASK, 42L, null, null,
                true, null, null, Map.of("name", "旧"), Map.of("name", "新"), false, true);
        AuditLogItem failed = new AuditLogItem(12L, Instant.EPOCH, 7, "管理员", "管理员",
                AuditAction.TASK_UPDATE, AuditTargetType.TASK, 42L, null, null,
                false, "STATE_CONFLICT", "当前状态不允许此操作", Map.of("name", "旧"), null, true, false);
        when(logs.page(eq(actor), isNull(), isNull(), isNull(), isNull(), isNull(),
                isNull(), eq(0), eq(20))).thenReturn(new PageResult<>(List.of(success, failed), 0, 20, 2, true));
        var mvc = MockMvcBuilders.standaloneSetup(
                new AuditLogController(logs, permissions, new AuthMetrics())).build();

        mvc.perform(get("/api/audit-logs").header("Authorization", "Bearer test"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.items[0].id").value(11))
                .andExpect(jsonPath("$.data.items[0].success").value(true))
                .andExpect(jsonPath("$.data.items[0].errorCode").doesNotExist())
                .andExpect(jsonPath("$.data.items[0].beforeJson.name").value("旧"))
                .andExpect(jsonPath("$.data.items[0].afterJson.name").value("新"))
                .andExpect(jsonPath("$.data.items[0].beforeTruncated").value(false))
                .andExpect(jsonPath("$.data.items[0].afterTruncated").value(true))
                .andExpect(jsonPath("$.data.items[1].id").value(12))
                .andExpect(jsonPath("$.data.items[1].success").value(false))
                .andExpect(jsonPath("$.data.items[1].errorCode").value("STATE_CONFLICT"))
                .andExpect(jsonPath("$.data.items[1].errorReason").isNotEmpty())
                .andExpect(jsonPath("$.data.items[1].beforeJson.name").value("旧"))
                .andExpect(jsonPath("$.data.items[1].afterJson").doesNotExist())
                .andExpect(jsonPath("$.data.items[1].beforeTruncated").value(true))
                .andExpect(jsonPath("$.data.items[1].afterTruncated").value(false));
    }
}
