package com.pandora.server.tests.UserTest;







import com.pandora.server.tests.shared.TestBusinessDate;
import com.pandora.server.tests.UserDepartmentTest.TestOrganizationPersonnel;
import com.pandora.server.tests.RolePermissionTest.MatrixRolePermissions;
import com.pandora.server.tests.RolePermissionTest.TestPermissions;
import com.pandora.server.tests.UserDepartmentTest.FakeUserAffiliationFacts;
import com.pandora.server.tests.shared.SqlCaptureStatementInspector;
import com.pandora.server.services.UserModule.UserFactsAdapter;
import com.pandora.server.services.UserModule.UserOperations;
import com.pandora.server.services.UserModule.CurrentActorPort;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.repositories.UserRepository.UserRepository.UserTableQuery;
import com.pandora.server.requests.PageResult;
import com.pandora.server.requests.UserDtos;
import com.pandora.server.schema.AccountStatus;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.User;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.UserService;
import jakarta.persistence.EntityManager;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.data.jpa.test.autoconfigure.DataJpaTest;
import org.springframework.boot.jdbc.test.autoconfigure.AutoConfigureTestDatabase;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.jdbc.Sql;

import java.util.ArrayList;
import java.util.List;
import java.util.Set;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;

/**
 * 人员内容搜索的真实 JPQL/SQL 验证。
 *
 * <p>SQLite 只用于测试，不连接开发库或业务库；Flyway 关闭，表由测试内 DDL 建立。
 * 本测试通过生产 {@link UserService} 的 list 入口执行生产 {@link UserRepository} 查询，
 * 覆盖字段 OR、状态 AND、去重、分页 total、空关键词、特殊字符与未声明字段排除。
 */
@DataJpaTest(properties = {
        "spring.config.import=",
        "spring.flyway.enabled=false",
        "spring.jpa.hibernate.ddl-auto=none",
        "spring.jpa.database-platform=org.hibernate.community.dialect.SQLiteDialect",
        "spring.jpa.properties.hibernate.session_factory.statement_inspector="
                + "com.pandora.server.tests.shared.SqlCaptureStatementInspector",
        "spring.datasource.hikari.maximum-pool-size=2",
        "spring.datasource.hikari.minimum-idle=1"
})
@AutoConfigureTestDatabase(replace = AutoConfigureTestDatabase.Replace.NONE)
@Sql(statements = {
        "DROP TABLE IF EXISTS department", "DROP TABLE IF EXISTS team",
        "CREATE TABLE department(dept_id INTEGER PRIMARY KEY,status VARCHAR(16))",
        "CREATE TABLE team(team_id INTEGER PRIMARY KEY,dept_id INTEGER,status VARCHAR(16))",
        "DROP TABLE IF EXISTS app_user",
        "CREATE TABLE app_user ("
                + "user_id INTEGER PRIMARY KEY AUTOINCREMENT, "
                + "username VARCHAR(64) NOT NULL, "
                + "password_hash VARCHAR(100) NOT NULL, "
                + "real_name VARCHAR(64) NOT NULL, "
                + "id_card VARCHAR(18), email VARCHAR(128), birthday DATE, "
                + "position_name VARCHAR(16) NOT NULL, department_id INTEGER, team_id INTEGER, "
                + "phone VARCHAR(32), "
                + "mbti VARCHAR(4), avatar_object_key VARCHAR(255), "
                + "status VARCHAR(16) NOT NULL DEFAULT 'ENABLED', "
                + "created_at TIMESTAMP, updated_at TIMESTAMP, "
                + "UNIQUE (username))"
})
public class UserSearchSqliteTest {
    @org.springframework.test.context.bean.override.mockito.MockitoBean
    com.pandora.server.services.shared.ConditionalReadRevisions revisions;


    private static final String DATABASE_URL =
            "jdbc:sqlite:file:user-search-" + UUID.randomUUID() + "?mode=memory&cache=shared";

    @DynamicPropertySource
    static void sqliteDatabase(DynamicPropertyRegistry registry) {
        registry.add("spring.datasource.url", () -> DATABASE_URL);
        registry.add("spring.datasource.driver-class-name", () -> "org.sqlite.JDBC");
    }

    @Autowired
    private UserRepository users;

    @Autowired
    private EntityManager entityManager;

    private UserService service;
    private UserFact admin;
    private PermissionService permissions;

    @BeforeEach
    void setUp() {
        User adminUser = users.saveWithPassword(
                new User("root", "管理员", Position.ADMIN), "initial-password");
        admin = new UserFact(adminUser.getId(), Role.ADMIN);
        CurrentActorPort actors = authorization -> admin.id();
        permissions = new PermissionService(
                new MatrixRolePermissions(), actors, new UserFactsAdapter(users));
        var operations = new UserOperations(users,
                permissions,
                ignored -> {
        },
                new FakeUserAffiliationFacts(),
                ignored -> {
        },
                TestOrganizationPersonnel.service(users, ignored -> {
        }, ignored -> {
        }, new FakeUserDepartureRelations()),
                TestBusinessDate.configured());
        operations.setTableQuery(new UserTableQuery(entityManager));
        service = new UserService(operations);
    }

    private User user(String username, String realName, String phone) {
        User user = new User(username, realName, Position.STAFF);
        user.setPhone(phone);
        return users.saveWithPassword(user, "initial-password");
    }

    private PageResult<UserDtos.Summary> search(String keyword) {
        return service.list(admin, 0, 20, null, keyword);
    }

    private static List<Long> ids(PageResult<UserDtos.Summary> page) {
        return page.items().stream().map(UserDtos.Summary::userId).toList();
    }

    @Test
    void tableQueryCombinesLiteralFiltersAndStablePages() {
        User first = user("same-a", "同名_%", "13811111111");
        User second = user("same-b", "同名_%", "13822222222");
        user("same-c", "同名_other", "13833333333");
        entityManager.flush();
        var query = new UserTableQuery(entityManager);
        var filter = new UserTableQuery.Filter("same", "_%", "", "138", Set.of(Position.STAFF),
                Set.of(AccountStatus.ENABLED), "realName", false, null, null, false);
        var page1 = query.find(filter, org.springframework.data.domain.PageRequest.of(0, 1));
        var page2 = query.find(filter, org.springframework.data.domain.PageRequest.of(1, 1));
        assertEquals(2, page1.getTotalElements());
        assertEquals(2, page2.getTotalElements());
        assertEquals(first.getId(), page1.getContent().get(0).id());
        assertEquals(second.getId(), page2.getContent().get(0).id());
    }

    @Test
    void productionServiceCombinesFiltersAndRejectsInvalidQueries() {
        User first = user("alpha-one", "张三", "13811111111");
        User second = user("alpha-two", "张三", "13822222222");
        User disabled = user("alpha-disabled", "张三", "13833333333");
        disabled.setStatus(AccountStatus.DISABLED);
        users.save(disabled);
        entityManager.flush();
        var operations = new UserOperations(users, permissions, ignored -> {},
                new FakeUserAffiliationFacts(), ignored -> {},
                TestOrganizationPersonnel.service(users, ignored -> {}, ignored -> {}, new FakeUserDepartureRelations()),
                TestBusinessDate.configured());
        operations.setTableQuery(new UserTableQuery(entityManager));
        var actualService = new UserService(operations);
        var filters = new UserDtos.TableQuery(" 张 ", "alpha", "138", List.of("STAFF"),
                List.of("ENABLED"), "realName", "ASC", null, null, false);
        var page1 = actualService.list(admin, 0, 1, null, "alpha", filters);
        var page2 = actualService.list(admin, 1, 1, null, "alpha", filters);
        assertEquals(2, page1.total());
        assertEquals(2, page2.total());
        assertEquals(List.of(first.getId(), second.getId()), List.of(page1.items().get(0).userId(), page2.items().get(0).userId()));
        assertThrows(BusinessException.class, () -> actualService.list(admin, 0, 20, "ALL", null, filters));
        BusinessException invalidStatus = assertThrows(BusinessException.class,
                () -> actualService.list(admin, 0, 20, "ARCHIVED", "alpha"));
        assertEquals("VALIDATION_FAILED", invalidStatus.code());
        var invalid = new UserDtos.TableQuery(null, null, null, null, null, "passwordHash", "ASC", null, null, false);
        assertThrows(BusinessException.class, () -> actualService.list(admin, 0, 20, null, null, invalid));
        assertEquals(3, actualService.list(admin, 0, 20, "ALL", "alpha").total());
        entityManager.createNativeQuery("insert into department(dept_id,status) values (10,'ENABLED')").executeUpdate();
        first.setDepartmentId(10);
        disabled.setDepartmentId(10);
        users.save(first);
        users.save(disabled);
        entityManager.flush();
        var department = new UserDtos.TableQuery(null, null, null, null, null, null, null, 10, null, false);
        assertEquals(1, actualService.list(admin, 0, 20, null, "alpha", department).total());
        assertEquals(1, actualService.list(admin, 0, 20, "ALL", "alpha", department).total());
        assertEquals(0, actualService.list(admin, 0, 20, "DISABLED", "alpha", department).total());
        assertEquals(1, actualService.listOrganizationMembers(admin, 0, 20, 10, null, false, "alpha").total());
        var root = user("alpha-root", "管理员", "13844444444");
        root.setPosition(Position.ADMIN);
        users.save(root);
        entityManager.flush();
        assertEquals(4, actualService.list(admin, 0, 20, "ALL", "alpha").total());
        assertEquals(2, actualService.listOrganizationMembers(admin, 0, 20, null, null, false, "alpha").total());
    }

    @Test
    @DisplayName("真实 SQL：关键词在姓名/登录名/电话间 OR，大小写与空白归一，多字段命中只一条")
    void keywordMatchesEachFieldAndDeduplicates() {
        User byName = user("login-only", "Alice Zhang", "100");
        User byLogin = user("alice.login", "登录员", "200");
        User byPhone = user("phone-only", "电话员", "+86 138-ALICE");
        User byBoth = user("alice-both", "Alice Both", "300");
        user("carol", "Carol", "400");
        entityManager.flush();

        PageResult<UserDtos.Summary> result = search("  ALICE  ");

        assertEquals(List.of(byName.getId(), byLogin.getId(), byPhone.getId(), byBoth.getId()),
                ids(result));
        assertEquals(4, result.total());
        assertEquals(4, ids(result).stream().distinct().count());
    }

    @Test
    @DisplayName("真实 SQL：关键词与状态/逻辑删除 AND；无权限先拒绝")
    void keywordAndStatusAndPermissionAreAnded() {
        User enabled = user("alice-active", "Alice Active", "100");
        User disabled = user("alice-left", "Alice Left", "200");
        disabled.setStatus(AccountStatus.DISABLED);
        users.save(disabled);
        entityManager.flush();

        assertEquals(List.of(enabled.getId()), ids(search("alice")));
        assertEquals(List.of(disabled.getId()),
                ids(service.list(admin, 0, 20, "DISABLED", "alice")));

        UserService denied = new UserService(users,
                TestPermissions.denyingUsers(users),
                ignored -> {
        },
                new FakeUserAffiliationFacts(),
                ignored -> {
        },
                TestOrganizationPersonnel.service(users, ignored -> {
        }, ignored -> {
        }, new FakeUserDepartureRelations()),
                TestBusinessDate.configured());
        BusinessException ex = assertThrows(BusinessException.class,
                () -> denied.list(admin, 0, 20, null, "alice"));
        assertEquals("FORBIDDEN", ex.code());
    }

    @Test
    @DisplayName("真实 SQL：status=ALL 一次查询包含两种状态，统一排序与 total")
    void allStatusUsesOneUnifiedQuery() {
        User enabled = user("alice-active", "Alice Active", "100");
        User disabled = user("alice-left", "Alice Left", "200");
        disabled.setStatus(AccountStatus.DISABLED);
        users.save(disabled);
        entityManager.flush();

        SqlCaptureStatementInspector.clear();
        PageResult<UserDtos.Summary> first = service.list(admin, 0, 1, "ALL", "alice");
        PageResult<UserDtos.Summary> second = service.list(admin, 1, 1, "ALL", "alice");

        assertEquals(List.of(enabled.getId(), disabled.getId()),
                List.of(first.items().get(0).userId(), second.items().get(0).userId()));
        assertEquals(2, first.total());
        assertEquals(2, second.total());
        assertFalse(first.last());
        assertTrue(second.last());

        List<String> sql = SqlCaptureStatementInspector.statements();
        assertEquals(2, sql.stream().filter(statement -> statement.startsWith("select ")
                && !statement.startsWith("select count(") && statement.contains(" from app_user ")).count());
        assertEquals(2, sql.stream().filter(statement -> statement.startsWith("select count(")).count());
        assertTrue(sql.stream().noneMatch(statement -> statement.contains(" union ")));
    }

    @Test
    @DisplayName("真实 SQL：分页不重不漏，total 与最终去重集合一致")
    void paginationAndTotalUseFinalDeduplicatedSet() {
        List<Long> expected = new ArrayList<>();
        for (int i = 0; i < 5; i++) {
            expected.add(user("alice-" + i, "Alice " + i, "100" + i).getId());
        }
        entityManager.flush();

        PageResult<UserDtos.Summary> first = service.list(admin, 0, 2, null, "ALICE");
        PageResult<UserDtos.Summary> second = service.list(admin, 1, 2, null, "ALICE");
        PageResult<UserDtos.Summary> last = service.list(admin, 2, 2, null, "ALICE");

        List<Long> seen = new ArrayList<>();
        seen.addAll(ids(first));
        seen.addAll(ids(second));
        seen.addAll(ids(last));
        assertEquals(expected, seen);
        assertEquals(5, first.total());
        assertEquals(5, second.total());
        assertEquals(5, last.total());
        assertEquals(2, first.items().size());
        assertFalse(first.last());
        assertTrue(last.last());
    }

    @Test
    @DisplayName("真实 SQL：空关键词不限制内容，状态仍生效")
    void blankKeywordDoesNotRestrictContent() {
        User active = user("active", "Active", "100");
        User disabled = user("left", "Left", "200");
        disabled.setStatus(AccountStatus.DISABLED);
        users.save(disabled);
        entityManager.flush();

        List<Long> baseline = ids(service.list(admin, 0, 20, null, null));
        assertEquals(List.of(admin.id(), active.getId()), baseline);
        assertEquals(baseline, ids(service.list(admin, 0, 20, null, "")));
        assertEquals(baseline, ids(service.list(admin, 0, 20, null, "   ")));
        assertEquals(List.of(disabled.getId()),
                ids(service.list(admin, 0, 20, "DISABLED", "   ")));
    }

    @Test
    @DisplayName("真实 SQL：%/ /! 按字面匹配，不展开为通配符")
    void specialCharactersAreLiteralInRealSql() {
        User percent = user("percent", "Percent", "100%ok");
        User underscore = user("under", "Under_score", "200");
        User bang = user("bang", "Bang!Name", "300");
        user("normal", "Normal", "400");
        entityManager.flush();

        assertEquals(List.of(percent.getId()), ids(search("%")));
        assertEquals(List.of(underscore.getId()), ids(search("_")));
        assertEquals(List.of(bang.getId()), ids(search("!")));
    }

    @Test
    @DisplayName("真实 SQL：密码散列、认证信息与职位枚举不参与搜索")
    void undeclaredFieldsAreNotSearched() {
        User leader = user("leader", "Leader", "123");
        leader.setPosition(Position.TEAM_LEAD);
        users.save(leader);
        entityManager.flush();

        assertTrue(ids(search("团队长")).isEmpty());
        assertTrue(ids(search("$2a$")).isEmpty());
        assertTrue(ids(search("initial-password")).isEmpty());
    }
}
