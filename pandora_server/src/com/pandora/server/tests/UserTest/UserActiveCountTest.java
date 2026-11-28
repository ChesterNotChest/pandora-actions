package com.pandora.server.tests.UserTest;






import com.pandora.server.tests.shared.TestBusinessDate;
import com.pandora.server.tests.UserDepartmentTest.TestOrganizationPersonnel;
import com.pandora.server.tests.shared.EntityIds;
import com.pandora.server.tests.RolePermissionTest.TestPermissions;
import com.pandora.server.tests.UserDepartmentTest.FakeUserAffiliationFacts;
import com.pandora.server.services.UserModule.UserFactsAdapter;
import com.pandora.server.repositories.RolePermissionRepository.RolePermissionRepository;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.schema.AccountStatus;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.RolePermission;
import com.pandora.server.schema.User;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.UserService;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.util.List;
import java.util.Optional;
import java.util.concurrent.atomic.AtomicLong;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;

/**
 * 在岗计数的服务层合同：真实 {@link UserService} 与 {@link PermissionService}，
 * 只把用户存储、矩阵与跨模块事实换成内存替身，不连接数据库。
 *
 * <p>覆盖 Q08 要核实的边界：五个职位读到同一全公司计数、DISABLED 排除、
 * 空集合为 0、查询失败不被吞成 0，以及显式 {@code stp:view:user} 时仍被矩阵
 * 拒绝 —— 后者证明计数没有绕过权限调用。
 */
public class UserActiveCountTest {

    private static final AtomicLong IDS = new AtomicLong(4000);

    private final InMemoryUserRepository users = new InMemoryUserRepository();
    private final FakeUserAffiliationFacts affiliationFacts = new FakeUserAffiliationFacts();
    private final FakeUserDepartureRelations departureRelations = new FakeUserDepartureRelations();

    private User givenUser(String username, Position position) {
        User user = new User(username, username + "姓名", position);
        EntityIds.assign(user, "id", IDS.incrementAndGet());
        return users.saveWithPassword(user, "initial-password");
    }

    private UserService service(UserRepository repository, PermissionService permissions) {
        return new UserService(repository,
                permissions,
                ignored -> { },
                affiliationFacts,
                ignored -> { },
                TestOrganizationPersonnel.service(repository, ignored -> { }, ignored -> { }, departureRelations),
                TestBusinessDate.configured());
    }

    private UserService service(UserRepository repository) {
        return service(repository, TestPermissions.forUsers(repository));
    }

    @Test
    @DisplayName("五职位读取同一全公司 ENABLED 计数；DISABLED 不计入且不读组织归属")
    void everyPositionReadsSameCompanyWideEnabledCount() {
        List<User> active = List.of(
                givenUser("admin", Position.ADMIN),
                givenUser("founder", Position.FOUNDER),
                givenUser("head", Position.DEPT_HEAD),
                givenUser("lead", Position.TEAM_LEAD),
                givenUser("staff", Position.STAFF));
        User departed = givenUser("departed", Position.STAFF);
        departed.setStatus(AccountStatus.DISABLED);
        users.save(departed);

        UserService service = service(users);
        for (User actor : active) {
            assertEquals(5L, service.activeCount(TestPermissions.fact(actor)).activeCount(),
                    "职位 " + actor.getPosition().label());
        }
        // 计数只做状态过滤；组织归属事实不参与，也不应按部门/团队裁剪。
        assertEquals(0, affiliationFacts.findCalls(), "计数不应读取组织归属");
    }

    @Test
    @DisplayName("真空人员集合返回 0")
    void emptyCompanyReturnsZero() {
        InMemoryUserRepository empty = new InMemoryUserRepository();
        UserService service = service(empty);

        assertEquals(0L,
                service.activeCount(new UserFact(1, Role.ADMIN)).activeCount());
    }

    @Test
    @DisplayName("计数查询失败向外传播，不伪装成 0")
    void countFailurePropagatesInsteadOfZero() {
        UserRepository failing = new FailingCountRepository();
        UserService service = service(failing);

        IllegalStateException error = assertThrows(IllegalStateException.class,
                () -> service.activeCount(new UserFact(1, Role.ADMIN)));
        assertEquals("count query failed", error.getMessage());
    }

    @Test
    @DisplayName("矩阵显式 stp:view:user 时仍拒绝，且不执行计数（未绕过矩阵）")
    void explicitStpViewUserStillDeniesBeforeCount() {
        CountingRepository counting = new CountingRepository();
        PermissionService permissions = new PermissionService(new StpUserViewMatrix(),
                authorization -> {
                    throw new BusinessException(
                            "UNAUTHENTICATED", 401, "测试环境未接认证");
                },
                new UserFactsAdapter(counting));
        UserService service = service(counting, permissions);

        BusinessException error = assertThrows(BusinessException.class,
                () -> service.activeCount(new UserFact(1, Role.EMPLOYEE)));

        assertEquals("FORBIDDEN", error.code());
        assertEquals(403, error.status());
        assertEquals(0, counting.countCalls(), "被矩阵拒绝时不得先查计数");
    }

    private static RolePermission permission(String entity) {
        return new StubRolePermission(entity);
    }

    private static final class StubRolePermission extends RolePermission {

        private final String entity;

        private StubRolePermission(String entity) {
            this.entity = entity;
        }

        @Override
        public String getPermissionEntityName() {
            return entity;
        }
    }

    private static final class StpUserViewMatrix implements RolePermissionRepository {

        @Override
        public Optional<RolePermission> findActive(Role role, String operation, String resource) {
            if ("view".equals(operation) && "user".equals(resource)) {
                return Optional.of(permission("stp:view:user"));
            }
            return Optional.empty();
        }

        @Override
        public int insertIfAbsent(String role, String entity, String operation, String resource) {
            return 0;
        }
    }

    private static final class CountingRepository extends InMemoryUserRepository {

        private int countCalls;

        @Override
        public long countByStatus(AccountStatus status) {
            countCalls++;
            return super.countByStatus(status);
        }

        int countCalls() {
            return countCalls;
        }
    }

    private static final class FailingCountRepository extends InMemoryUserRepository {

        @Override
        public long countByStatus(AccountStatus status) {
            throw new IllegalStateException("count query failed");
        }
    }
}
