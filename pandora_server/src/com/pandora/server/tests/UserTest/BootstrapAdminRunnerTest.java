package com.pandora.server.tests.UserTest;





import com.pandora.server.tests.shared.TestBusinessDate;
import com.pandora.server.tests.UserDepartmentTest.TestOrganizationPersonnel;
import com.pandora.server.tests.RolePermissionTest.TestPermissions;
import com.pandora.server.tests.UserDepartmentTest.FakeUserAffiliationFacts;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.User;
import com.pandora.server.services.UserModule.BootstrapAdminRunner;
import com.pandora.server.services.UserModule.UserOperations;
import com.pandora.server.services.UserService;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/** 首次管理员引导：只认部署配置、只在空库动作、不保存明文。 */
public class BootstrapAdminRunnerTest {

    private final InMemoryUserRepository users = new InMemoryUserRepository();

    /** 引导写入只依赖用户仓储；其余依赖不参与 bootstrapAdmin 行为，按空实现装配。 */
    private static UserService serviceFor(UserRepository users) {
        return new UserService(new UserOperations(
                users, TestPermissions.forUsers(users), ignored -> { },
                new FakeUserAffiliationFacts(), ignored -> { },
                TestOrganizationPersonnel.service(users, ignored -> { }, ignored -> { },
                        new FakeUserDepartureRelations()),
                TestBusinessDate.configured()));
    }

    private static BootstrapAdminRunner runner(
            UserRepository users, String username, String password, String realName) {
        return new BootstrapAdminRunner(serviceFor(users), username, password, realName);
    }

    @Test
    @DisplayName("空库且配置完整：建立管理员，库中只有散列")
    void createsFirstAdminFromConfiguration() {
        runner(users, "root", "initial-password", "系统管理员").run(null);

        User admin = users.findByUsername("root").orElseThrow();
        assertEquals(Position.ADMIN, admin.getPosition());
        assertEquals("系统管理员", admin.getRealName());
        assertTrue(users.passwordMatches(admin, "initial-password"));
        assertTrue(admin.getPasswordHash().startsWith("$2"));
    }

    @Test
    @DisplayName("首个管理员保留配置中的原字符大小写")
    void preservesConfiguredUsernameCase() {
        runner(users, "Admin", "initial-password", "系统管理员").run(null);

        User admin = users.findByUsername("Admin").orElseThrow();
        assertEquals("Admin", admin.getUsername());
        assertTrue(users.findByUsername("admin").isEmpty());
    }

    @Test
    @DisplayName("已有任何用户时不再引导，避免重启覆盖既有账号")
    void doesNothingWhenDatabaseHasUsers() {
        users.saveWithPassword(new User("existing", "既有人", Position.STAFF), "existing-password");

        runner(users, "root", "initial-password", "管理员").run(null);

        assertTrue(users.findByUsername("root").isEmpty());
        assertEquals(1, users.count());
    }

    @Test
    @DisplayName("未配置时跳过；配置不完整或口令不合规时启动失败")
    void refusesIncompleteOrWeakConfiguration() {
        runner(users, "", "", "管理员").run(null);
        assertTrue(users.findByUsername("root").isEmpty());

        assertThrows(IllegalStateException.class,
                () -> runner(users, "root", "", "管理员").run(null));
        assertThrows(IllegalStateException.class,
                () -> runner(users, "root", "short", "管理员").run(null));
        // 73 个 UTF-8 字节超过 BCrypt 的 72 字节有效输入上限。
        assertThrows(IllegalStateException.class,
                () -> runner(users, "root", "a".repeat(73), "管理员").run(null));
        assertTrue(users.findByUsername("root").isEmpty());
    }
}
