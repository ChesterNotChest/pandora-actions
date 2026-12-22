package com.pandora.server.tests.GoalTest;
import com.pandora.server.tests.UserTest.InMemoryAuthSessionRepository;
import com.pandora.server.tests.UserTest.InMemoryUserRepository;
import com.pandora.server.tests.shared.MutableClock;




import com.pandora.server.services.UserModule.UserFactsAdapter;
import com.pandora.server.controller.GlobalExceptionHandler;
import com.pandora.server.controller.GoalController;
import com.pandora.server.repositories.GoalRepository.GoalHomeRepository;
import com.pandora.server.repositories.GoalRepository.GoalHomeSlotRepository;
import com.pandora.server.repositories.GoalRepository.GoalRepository;
import com.pandora.server.repositories.RolePermissionRepository.RolePermissionRepository;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.RolePermission;
import com.pandora.server.schema.User;
import com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder;
import com.pandora.server.services.UserModule.AuthMetrics;
import com.pandora.server.services.AuthService;
import com.pandora.server.services.EmployeeContractExpiryReminderService;
import com.pandora.server.services.AuthSessionService;
import com.pandora.server.services.GoalService;
import com.pandora.server.services.UserModule.LoginAttemptGuard;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.UserModule.UserFacts;
import org.junit.jupiter.api.Test;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;

import java.util.Optional;

import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

public class GoalFirstLoginAuthorizationTest {
    @Test
// 修改输入：改 users.saveWithPassword 的员工账号/密码、login 使用的账号密码，以及 PUT 请求的目标编号 42、伪造角色头和原文“不能保存”。
// 权限拒绝数据由 rules.findActive 的 stp:edit:goal 设置；改账号、路径或原文后需同步调整 403 与 goals 零交互断言。
    void firstEmployeeLoginStillCannotEditEvenWithForgedRoleHeader() throws Exception {
        var clock = MutableClock.utc("2026-10-18T00:00:00Z");
        var users = new InMemoryUserRepository();
        users.saveWithPassword(new User("staff", "员工", Position.STAFF), "password-1");
        var sessions = new AuthSessionService(new InMemoryAuthSessionRepository(), clock, 3600);
        var auth = new AuthService(users, sessions,
                new LoginAttemptGuard(clock, 10, 50, 900, 300, 600), new AuthMetrics(), clock,
                mock(EmployeeContractExpiryReminderService.class));
        var rules = mock(RolePermissionRepository.class);
        var denied = mock(RolePermission.class);
        when(denied.getPermissionEntityName()).thenReturn("stp:edit:goal");
        when(rules.findActive(Role.EMPLOYEE, "edit", "goal")).thenReturn(Optional.of(denied));
        var permissions = new PermissionService(rules, auth::currentActorId, new UserFactsAdapter(users));
        var goals = mock(GoalRepository.class);
        var service = new GoalService(goals, mock(GoalHomeRepository.class),
                mock(GoalHomeSlotRepository.class), permissions, clock,
                AdminAuditRecorder.NOOP, mock(UserFacts.class));
        var mvc = MockMvcBuilders.standaloneSetup(new GoalController(permissions, service))
                .setControllerAdvice(new GlobalExceptionHandler()).build();

        String token = auth.login("staff", "password-1", "127.0.0.1").token();
        mvc.perform(put("/api/goals/42").header("Authorization", "Bearer " + token)
                        .header("X-Role", "ADMIN").contentType(MediaType.APPLICATION_JSON)
                        .content("{\"content\":\"不能保存\"}"))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.error.code").value("FORBIDDEN"));
        verifyNoInteractions(goals);
    }
}
