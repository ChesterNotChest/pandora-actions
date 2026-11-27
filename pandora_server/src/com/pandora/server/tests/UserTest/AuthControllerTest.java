package com.pandora.server.tests.UserTest;


import com.pandora.server.tests.shared.MutableClock;
import com.jayway.jsonpath.JsonPath;
import com.pandora.server.controller.AuthController;
import com.pandora.server.controller.GlobalExceptionHandler;
import com.pandora.server.schema.AccountStatus;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.User;
import com.pandora.server.services.UserModule.AuthMetrics;
import com.pandora.server.services.AuthService;
import com.pandora.server.services.AuthSessionService;
import com.pandora.server.controller.ClientAddress;
import com.pandora.server.services.UserModule.LoginAttemptGuard;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/**
 * 认证 HTTP 合同：登录、当前会话、管理端准入、退出与统一失败响应。
 *
 * <p>控制器、异常处理与认证服务都是生产实现；仅用户/会话存储换成内存替身。
 */
public class AuthControllerTest {

    private static final String PASSWORD = "correct-horse";

    private final InMemoryUserRepository users = new InMemoryUserRepository();
    private final InMemoryAuthSessionRepository sessionRepository = new InMemoryAuthSessionRepository();
    private final MutableClock clock = MutableClock.utc("2026-10-18T00:00:00Z");

    private MockMvc mvc() {
        AuthSessionService sessions = new AuthSessionService(sessionRepository, clock, 3600);
        LoginAttemptGuard guard = new LoginAttemptGuard(clock, 10, 50, 900, 300, 600);
        AuthService auth = new AuthService(users, sessions, guard, new AuthMetrics(), clock);
        return MockMvcBuilders.standaloneSetup(new AuthController(auth, new ClientAddress("")))
                .setControllerAdvice(new GlobalExceptionHandler())
                .build();
    }

    private User givenUser(String username, Position position) {
        return users.saveWithPassword(new User(username, username + "姓名", position), PASSWORD);
    }

    private static String loginBody(String username, String password) {
        return "{\"username\":\"" + username + "\",\"password\":\"" + password + "\"}";
    }

    @Test
    @DisplayName("员工端登录与 me：统一响应体、令牌与身份字段")
    void fieldLoginAndSessionValidation() throws Exception {
        givenUser("alice", Position.STAFF);
        MockMvc mvc = mvc();

        String body = mvc.perform(post("/api/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(loginBody("alice", PASSWORD)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true))
                .andExpect(jsonPath("$.data.user.username").value("alice"))
                .andExpect(jsonPath("$.data.user.position").value("员工"))
                .andExpect(jsonPath("$.data.adminAdmission").value("NOT_APPLICABLE"))
                .andExpect(jsonPath("$.data.mustChangePassword").doesNotExist())
                .andExpect(jsonPath("$.data.user.mustChangePassword").doesNotExist())
                .andExpect(jsonPath("$.data.token").isNotEmpty())
                .andReturn().getResponse().getContentAsString();

        String token = JsonPath.read(body, "$.data.token");
        mvc.perform(get("/api/auth/me").header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.user.userId").value(users.findByUsername("alice").orElseThrow().getId()))
                .andExpect(jsonPath("$.data.user.passwordHash").doesNotExist());
    }

    @Test
    @DisplayName("员工以正确凭据登录管理端：签发管理端会话与准入通过")
    void employeeAdminLoginIsGrantedWithoutPositionGate() throws Exception {
        User user = givenUser("staff", Position.STAFF);
        MockMvc mvc = mvc();

        String body = mvc.perform(post("/api/admin/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(loginBody("staff", PASSWORD)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true))
                .andExpect(jsonPath("$.data.adminAdmission").value("GRANTED"))
                .andExpect(jsonPath("$.data.token").isNotEmpty())
                .andExpect(jsonPath("$.data.user.userId").value(user.getId()))
                .andExpect(jsonPath("$.data.user.position").value("员工"))
                .andReturn().getResponse().getContentAsString();
        String token = "Bearer " + JsonPath.read(body, "$.data.token");

        mvc.perform(get("/api/admin/auth/me").header("Authorization", token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.adminAdmission").value("GRANTED"))
                .andExpect(jsonPath("$.data.user.position").value("员工"));
    }

    @Test
    @DisplayName("有效凭据不因职位而拒绝；职位变化后管理端会话仍有效")
    void validEmployeeCredentialsReachAdminLoginWithoutPositionRejection() throws Exception {
        User user = givenUser("lead", Position.TEAM_LEAD);
        MockMvc mvc = mvc();

        String body = mvc.perform(post("/api/admin/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(loginBody("lead", PASSWORD)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.adminAdmission").value("GRANTED"))
                .andReturn().getResponse().getContentAsString();
        String token = "Bearer " + JsonPath.read(body, "$.data.token");

        mvc.perform(get("/api/admin/auth/me").header("Authorization", token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.adminAdmission").value("GRANTED"));

        user.setPosition(Position.STAFF);
        users.save(user);

        // 职位变化不单独使管理端会话失效；身份按当前事实返回。
        mvc.perform(get("/api/admin/auth/me").header("Authorization", token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.adminAdmission").value("GRANTED"))
                .andExpect(jsonPath("$.data.user.position").value("员工"));
    }

    @Test
    @DisplayName("管理端登录的未知账号、错误密码与停用账号统一 401")
    void adminLoginFailuresAreIndistinguishable() throws Exception {
        User disabled = givenUser("disabled", Position.STAFF);
        disabled.setStatus(AccountStatus.DISABLED);
        users.save(disabled);
        MockMvc mvc = mvc();

        for (String[] attempt : new String[][]{
                {"nobody", PASSWORD},
                {"disabled", PASSWORD},
                {"disabled", "wrong"}}) {
            mvc.perform(post("/api/admin/auth/login")
                            .contentType(MediaType.APPLICATION_JSON)
                            .content(loginBody(attempt[0], attempt[1])))
                    .andExpect(status().isUnauthorized())
                    .andExpect(jsonPath("$.success").value(false))
                    .andExpect(jsonPath("$.error.code").value("UNAUTHENTICATED"))
                    .andExpect(jsonPath("$.error.fields.adminAdmission").doesNotExist())
                    .andExpect(jsonPath("$.data").doesNotExist());
        }
    }

    @Test
    @DisplayName("登录失败统一 401；退出后同一凭据 401；停用账号 401")
    void loginFailuresLogoutAndDisabledSessions() throws Exception {
        User user = givenUser("alice", Position.STAFF);
        MockMvc mvc = mvc();

        mvc.perform(post("/api/auth/login").contentType(MediaType.APPLICATION_JSON)
                        .content(loginBody("nobody", PASSWORD)))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.error.code").value("UNAUTHENTICATED"));
        mvc.perform(post("/api/auth/login").contentType(MediaType.APPLICATION_JSON)
                        .content(loginBody("alice", "wrong")))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.error.code").value("UNAUTHENTICATED"));

        String body = mvc.perform(post("/api/auth/login").contentType(MediaType.APPLICATION_JSON)
                        .content(loginBody("alice", PASSWORD)))
                .andExpect(status().isOk()).andReturn().getResponse().getContentAsString();
        String token = "Bearer " + JsonPath.read(body, "$.data.token");

        mvc.perform(post("/api/auth/logout").header("Authorization", token))
                .andExpect(status().isOk());
        mvc.perform(get("/api/auth/me").header("Authorization", token))
                .andExpect(status().isUnauthorized());
        // 重复退出不恢复凭据。
        mvc.perform(post("/api/auth/logout").header("Authorization", token))
                .andExpect(status().isOk());

        String active = JsonPath.read(mvc.perform(post("/api/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(loginBody("alice", PASSWORD)))
                .andExpect(status().isOk()).andReturn().getResponse().getContentAsString(),
                "$.data.token");
        user.setStatus(AccountStatus.DISABLED);
        users.save(user);
        mvc.perform(get("/api/auth/me").header("Authorization", "Bearer " + active))
                .andExpect(status().isUnauthorized());
    }

    @Test
    @DisplayName("缺失或伪造凭据一律 401，不泄露账号存在性")
    void missingOrForgedCredentialsAreUnauthenticated() throws Exception {
        MockMvc mvc = mvc();

        mvc.perform(get("/api/auth/me"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.error.code").value("UNAUTHENTICATED"));
        mvc.perform(get("/api/auth/me").header("Authorization", "Bearer " + "a".repeat(43)))
                .andExpect(status().isUnauthorized());
    }
}
