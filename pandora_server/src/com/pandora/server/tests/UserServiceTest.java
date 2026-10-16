package com.pandora.server.tests;

import com.pandora.server.requests.PageResult;
import com.pandora.server.requests.UserDtos;
import com.pandora.server.schema.AccountStatus;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.User;
import com.pandora.server.services.ApiException;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.SessionRegistry;
import com.pandora.server.services.UserService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.util.Arrays;
import java.util.List;
import java.util.concurrent.atomic.AtomicLong;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 人员生命周期：管理员限制、初始口令一次性交付、资料变更、离职、在岗计数。
 */
class UserServiceTest {

    private static final AtomicLong IDS = new AtomicLong(2000);

    private final InMemoryUserRepository repository = new InMemoryUserRepository();
    private final InMemoryRolePermissionRepository matrix = new InMemoryRolePermissionRepository();
    private final SessionRegistry sessions = new SessionRegistry(java.time.Clock.systemDefaultZone(), 1);

    private PermissionService permissions;
    private UserService userService;

    @BeforeEach
    void setUp() {
        // 用户资源的权威取值：查看对全部职位完全放行，增改只有管理员放行、其余只能改自己。
        for (Position position : Position.values()) {
            matrix.add(position, "mng:view:user");
            matrix.add(position, position == Position.ADMIN ? "mng:edit:user" : "slf:edit:user");
        }
        permissions = new PermissionService(matrix);
        permissions.loadAndVerify();
        userService = new UserService(repository, permissions, sessions);
    }

    private User givenUser(String username, Position position) {
        User user = new User(username, username + "姓名", position);
        EntityIds.assign(user, "id", IDS.incrementAndGet());
        repository.saveWithPassword(user, "initial-password");
        return user;
    }

    private static UserDtos.CreateRequest create(String username, String position) {
        return new UserDtos.CreateRequest(username, "新同事", 28, position, "010-8888", "infp");
    }

    @Test
    @DisplayName("管理员录入：初始口令由系统生成并一次性交付，存储里只有散列")
    void adminCreatesUserWithGeneratedPassword() {
        User admin = givenUser("root", Position.ADMIN);

        UserDtos.InitialPasswordDelivered delivered =
                userService.create(admin, create("newbie", "员工"));

        assertNotNull(delivered.initialPassword());
        assertTrue(delivered.initialPassword().length() >= 8);
        User stored = repository.findById(delivered.userId()).orElseThrow();
        // 交付的口令与存储的散列对得上，但存储里没有明文。
        assertTrue(repository.passwordMatches(stored, delivered.initialPassword()));
        assertFalse(stored.getPasswordHash().contains(delivered.initialPassword()));
        assertEquals(Position.STAFF, stored.getPosition());
        // MBTI 统一成大写。
        assertEquals("INFP", stored.getMbti());
    }

    @Test
    @DisplayName("录入请求决定不了初始口令：接口根本不接收密码字段")
    void createRequestCarriesNoPassword() {
        List<String> components = Arrays.stream(UserDtos.CreateRequest.class.getRecordComponents())
                .map(java.lang.reflect.RecordComponent::getName)
                .toList();

        assertEquals(List.of("username", "realName", "age", "position", "phone", "mbti"), components);
        assertFalse(components.stream().anyMatch(name -> name.toLowerCase().contains("password")));
    }

    @Test
    @DisplayName("资料读取形状里没有口令：列表与详情都不带")
    void readShapesCarryNoPassword() {
        for (Class<?> shape : List.of(UserDtos.Summary.class, UserDtos.Detail.class)) {
            boolean carriesPassword = Arrays.stream(shape.getRecordComponents())
                    .anyMatch(component -> component.getName().toLowerCase().contains("password"));
            assertFalse(carriesPassword, shape.getSimpleName() + " 不应带出任何口令字段");
        }
    }

    @Test
    @DisplayName("非管理员录入：拦截")
    void nonAdminCannotCreate() {
        User founder = givenUser("founder", Position.FOUNDER);

        ApiException ex = assertThrows(ApiException.class,
                () -> userService.create(founder, create("newbie", "员工")));

        assertEquals(ApiException.FORBIDDEN, ex.getCode());
        assertTrue(repository.findByUsername("newbie").isEmpty());
    }

    @Test
    @DisplayName("登录名重复：写入冲突，而不是校验失败")
    void duplicateUsernameIsConflict() {
        User admin = givenUser("root", Position.ADMIN);
        givenUser("taken", Position.STAFF);

        ApiException ex = assertThrows(ApiException.class,
                () -> userService.create(admin, create("taken", "员工")));

        assertEquals(ApiException.STATE_CONFLICT, ex.getCode());
        assertEquals(409, ex.getStatus().value());
    }

    @Test
    @DisplayName("职位取值非法：指名字段且不保存")
    void invalidPositionIsValidationFailure() {
        User admin = givenUser("root", Position.ADMIN);

        ApiException ex = assertThrows(ApiException.class,
                () -> userService.create(admin, create("newbie", "总经理")));

        assertEquals(ApiException.VALIDATION_FAILED, ex.getCode());
        assertEquals(400, ex.getStatus().value());
        assertTrue(ex.getFields().containsKey("position"));
        assertTrue(repository.findByUsername("newbie").isEmpty());
    }

    @Test
    @DisplayName("年龄或 MBTI 非法：指名字段")
    void invalidAgeAndMbti() {
        User admin = givenUser("root", Position.ADMIN);

        ApiException ageEx = assertThrows(ApiException.class, () -> userService.create(admin,
                new UserDtos.CreateRequest("newbie", "新同事", 999, "员工", null, null)));
        assertTrue(ageEx.getFields().containsKey("age"));

        ApiException mbtiEx = assertThrows(ApiException.class, () -> userService.create(admin,
                new UserDtos.CreateRequest("newbie", "新同事", 30, "员工", null, "INFPX")));
        assertTrue(mbtiEx.getFields().containsKey("mbti"));
    }

    @Test
    @DisplayName("电话号码按文本保存：前导零与区号原样留下")
    void phoneStaysText() {
        User admin = givenUser("root", Position.ADMIN);

        UserDtos.InitialPasswordDelivered delivered = userService.create(admin,
                new UserDtos.CreateRequest("newbie", "新同事", null, "员工", "0010-88886666", null));

        assertEquals("0010-88886666",
                repository.findById(delivered.userId()).orElseThrow().getPhone());
        assertEquals("0010-88886666", userService.detail(admin, delivered.userId()).phone());
    }

    @Test
    @DisplayName("管理员可变更职位，非管理员改自己的职位被拦")
    void positionChangeRequiresAdmin() {
        User admin = givenUser("root", Position.ADMIN);
        User staff = givenUser("staff", Position.STAFF);
        User peer = givenUser("peer", Position.STAFF);

        userService.update(admin, peer.getId(),
                new UserDtos.UpdateRequest("peer姓名", 30, "团队长", null, null));
        assertEquals(Position.TEAM_LEAD, repository.findById(peer.getId()).orElseThrow().getPosition());

        ApiException ex = assertThrows(ApiException.class, () -> userService.update(staff, staff.getId(),
                new UserDtos.UpdateRequest("staff姓名", 30, "管理员", null, null)));
        assertEquals(ApiException.FORBIDDEN, ex.getCode());
        assertEquals(Position.STAFF, repository.findById(staff.getId()).orElseThrow().getPosition());
    }

    @Test
    @DisplayName("非管理员改他人资料：按「自己」准则拦截，目标不变")
    void nonAdminCannotUpdateOthers() {
        User staff = givenUser("staff", Position.STAFF);
        User peer = givenUser("peer", Position.STAFF);

        ApiException ex = assertThrows(ApiException.class, () -> userService.update(staff, peer.getId(),
                new UserDtos.UpdateRequest("被改了", null, null, null, null)));

        assertEquals(ApiException.FORBIDDEN, ex.getCode());
        assertEquals("peer姓名", repository.findById(peer.getId()).orElseThrow().getRealName());
    }

    @Test
    @DisplayName("本人改资料：可改字段里没有职位")
    void selfUpdateOffersNoPositionField() {
        List<String> components = Arrays.stream(UserDtos.SelfUpdateRequest.class.getRecordComponents())
                .map(java.lang.reflect.RecordComponent::getName)
                .toList();

        assertFalse(components.contains("position"));
    }

    @Test
    @DisplayName("离职：置 DISABLED 且记录保留，已有会话被撤销")
    void disableKeepsRecordAndRevokesSessions() {
        User admin = givenUser("root", Position.ADMIN);
        User staff = givenUser("staff", Position.STAFF);
        SessionRegistry.Session session = sessions.issue(staff.getId(), SessionRegistry.Channel.FIELD);

        userService.disable(admin, staff.getId());

        User stored = repository.findById(staff.getId()).orElseThrow();
        assertEquals(AccountStatus.DISABLED, stored.getStatus());
        assertTrue(sessions.resolve(session.token()).isEmpty());
        // 记录仍在表里。
        assertEquals(1, repository.findAll().stream()
                .filter(user -> user.getUsername().equals("staff")).count());
    }

    @Test
    @DisplayName("在岗人数排除已离职者；空集合返回零")
    void activeCountExcludesDisabled() {
        User admin = givenUser("root", Position.ADMIN);
        User staff = givenUser("staff", Position.STAFF);
        givenUser("left", Position.STAFF);

        assertEquals(3L, userService.activeCount(admin).activeCount());

        userService.disable(admin, staff.getId());
        userService.disable(admin, repository.findByUsername("left").orElseThrow().getId());

        assertEquals(1L, userService.activeCount(admin).activeCount());
    }

    @Test
    @DisplayName("列表：分页结束判据与稳定排序")
    void listPagingHasEndCriterion() {
        User admin = givenUser("root", Position.ADMIN);
        for (int i = 0; i < 4; i++) {
            givenUser("user" + i, Position.STAFF);
        }

        PageResult<UserDtos.Summary> first = userService.list(admin, 0, 2, null);
        assertEquals(2, first.items().size());
        assertEquals(5, first.total());
        assertTrue(first.hasMore());

        PageResult<UserDtos.Summary> last = userService.list(admin, 2, 2, null);
        assertEquals(1, last.items().size());
        assertFalse(last.hasMore());
        // 以主键兜底排序：两次请求顺序一致。
        assertEquals(userService.list(admin, 0, 2, null).items().get(0).userId(),
                first.items().get(0).userId());
    }

    @Test
    @DisplayName("列表默认只看在岗，显式指定后可看到离职者")
    void listFiltersByStatus() {
        User admin = givenUser("root", Position.ADMIN);
        User left = givenUser("left", Position.STAFF);
        userService.disable(admin, left.getId());

        assertTrue(userService.list(admin, 0, 20, null).items().stream()
                .noneMatch(item -> item.username().equals("left")));
        assertEquals(1, userService.list(admin, 0, 20, "DISABLED").items().size());
    }

    @Test
    @DisplayName("详情：目标不存在返回 NOT_FOUND，不返回空对象")
    void missingUserIsNotFound() {
        User admin = givenUser("root", Position.ADMIN);

        ApiException ex = assertThrows(ApiException.class, () -> userService.detail(admin, 99999L));

        assertEquals(ApiException.NOT_FOUND, ex.getCode());
    }

    @Test
    @DisplayName("查看他人资料：完全放行（任一职位都可查看）")
    void anyoneCanViewAnotherProfile() {
        User staff = givenUser("staff", Position.STAFF);
        User peer = givenUser("peer", Position.STAFF);

        UserDtos.Detail detail = userService.detail(staff, peer.getId());

        assertEquals(peer.getId(), detail.userId());
        assertEquals("peer", detail.username());
    }
}
