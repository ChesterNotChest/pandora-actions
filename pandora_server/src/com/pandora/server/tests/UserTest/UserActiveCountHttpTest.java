package com.pandora.server.tests.UserTest;





import com.pandora.server.tests.shared.TestBusinessDate;
import com.pandora.server.tests.UserDepartmentTest.TestOrganizationPersonnel;
import com.pandora.server.tests.RolePermissionTest.MatrixRolePermissions;
import com.pandora.server.tests.UserDepartmentTest.FakeUserAffiliationFacts;
import com.pandora.server.services.UserModule.UserFactsAdapter;
import com.pandora.server.controller.GlobalExceptionHandler;
import com.pandora.server.controller.UserController;
import com.pandora.server.services.UserModule.CurrentActorPort;
import com.pandora.server.schema.AccountStatus;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.User;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.UserService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/**
 * 在岗计数的 HTTP 边界：真实 {@link UserController} 与 {@link UserService}，
 * 只替换身份端口、用户存储、矩阵与跨模块事实，不启动 Spring 上下文、不连数据库。
 *
 * <p>验证无凭据/未知凭据/已离职用户均被 401 拦截，而在职员工可读取全公司计数。
 */
public class UserActiveCountHttpTest {

    private final InMemoryUserRepository users = new InMemoryUserRepository();
    private User admin;
    private User staff;
    private User departed;
    private MockMvc mvc;

    @BeforeEach
    void setUp() {
        admin = givenUser("admin", Position.ADMIN);
        staff = givenUser("staff", Position.STAFF);
        departed = givenUser("departed", Position.STAFF);
        departed.setStatus(AccountStatus.DISABLED);
        users.save(departed);

        CurrentActorPort actors = authorization -> {
            if ("Bearer admin".equals(authorization)) {
                return admin.getId();
            }
            if ("Bearer staff".equals(authorization)) {
                return staff.getId();
            }
            if ("Bearer departed".equals(authorization)) {
                return departed.getId();
            }
            throw new BusinessException("UNAUTHENTICATED", 401, "身份验证失败，请重新登录");
        };
        PermissionService permissions = new PermissionService(
                new MatrixRolePermissions(), actors, new UserFactsAdapter(users));
        UserService userService = new UserService(users,
                permissions,
                ignored -> { },
                new FakeUserAffiliationFacts(),
                ignored -> { },
                TestOrganizationPersonnel.service(users, ignored -> { }, ignored -> { }, new FakeUserDepartureRelations()),
                TestBusinessDate.configured());
        mvc = MockMvcBuilders.standaloneSetup(
                        new UserController(permissions, userService))
                .setControllerAdvice(new GlobalExceptionHandler())
                .build();
    }

    private User givenUser(String username, Position position) {
        return users.saveWithPassword(
                new User(username, username + "姓名", position), "initial-password");
    }

    @Test
    @DisplayName("无凭据或未知凭据：401，不读取计数")
    void missingOrUnknownCredentialsAreRejected() throws Exception {
        mvc.perform(get("/api/users/active-count"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.success").value(false))
                .andExpect(jsonPath("$.error.code").value("UNAUTHENTICATED"));

        mvc.perform(get("/api/users/active-count")
                        .header("Authorization", "Bearer no-such-session"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.error.code").value("UNAUTHENTICATED"));
    }

    @Test
    @DisplayName("已离职用户：即使旧凭据可解析出标识，也按未认证拒绝")
    void departedUserIsRejected() throws Exception {
        mvc.perform(get("/api/users/active-count")
                        .header("Authorization", "Bearer departed"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.success").value(false))
                .andExpect(jsonPath("$.error.code").value("UNAUTHENTICATED"));
    }

    @Test
    @DisplayName("在职员工：读取全公司 ENABLED 计数，DISABLED 不计入")
    void activeEmployeeReadsCompanyWideCount() throws Exception {
        mvc.perform(get("/api/users/active-count")
                        .header("Authorization", "Bearer staff"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true))
                .andExpect(jsonPath("$.data.activeCount").value(2));
    }
}
