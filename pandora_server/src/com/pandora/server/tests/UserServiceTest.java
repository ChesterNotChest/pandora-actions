package com.pandora.server.tests;

import com.pandora.server.requests.PageResult;
import com.pandora.server.requests.UserDtos;
import com.pandora.server.schema.AccountStatus;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.User;
import com.pandora.server.services.BusinessException;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import com.pandora.server.services.UserService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;
import java.util.concurrent.atomic.AtomicLong;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 人员生命周期：初始口令一次性交付、资料变更、离职、在岗计数、口令维护。
 *
 * <p>越权判定按权限矩阵走 {@code PermissionService}：测试用的是与种子数据
 * 同形的内存矩阵，因此「管理员能改别人、员工只能改自己」这类结论来自矩阵，
 * 而不是被测代码里的分支。
 */
class UserServiceTest {

    private static final AtomicLong IDS = new AtomicLong(2000);

    private final InMemoryUserRepository repository = new InMemoryUserRepository();
    private final List<Long> revokedUserIds = new ArrayList<>();

    private UserService userService;

    @BeforeEach
    void setUp() {
        userService = new UserService(repository, TestPermissions.forUsers(repository),
                revokedUserIds::add);
    }

    private User givenUser(String username, Position position) {
        User user = new User(username, username + "姓名", position);
        EntityIds.assign(user, "id", IDS.incrementAndGet());
        repository.saveWithPassword(user, "initial-password");
        return user;
    }

    /** 权限判定用的身份事实：与控制器解析出来的形状一致。 */
    private static UserFact actor(User user) {
        return TestPermissions.fact(user);
    }

    private static UserDtos.CreateRequest create(String username, String position) {
        return new UserDtos.CreateRequest(username, "新同事", 28, position, "010-8888", "infp");
    }

    @Test
    void searchFiltersBeforePaginationAndRespectsAccountStatus() {
        User admin = givenUser("root", Position.ADMIN);
        User first = givenUser("search-first", Position.STAFF);
        User second = givenUser("search-second", Position.STAFF);
        User disabled = givenUser("search-disabled", Position.STAFF);
        userService.disable(actor(admin), disabled.getId());
        var page = userService.list(actor(admin), 0, 1, null, " search- ");
        assertEquals(2, page.total());
        assertEquals(first.getId(), page.items().get(0).userId());
        assertFalse(page.last());
        var last = userService.list(actor(admin), 1, 1, null, "search-");
        assertEquals(second.getId(), last.items().get(0).userId());
        assertTrue(last.last());
        assertEquals(1, userService.list(actor(admin), 0, 20, "DISABLED", "search-").total());
    }

    @Test
    @DisplayName("管理员录入：初始口令由系统生成并一次性交付，存储里只有散列")
    void adminCreatesUserWithGeneratedPassword() {
        User admin = givenUser("root", Position.ADMIN);

        UserDtos.InitialPasswordDelivered delivered =
                userService.create(actor(admin), create("newbie", "员工"));

        assertNotNull(delivered.initialPassword());
        assertTrue(delivered.initialPassword().length() >= 8);
        // record 默认 toString 会带出一次性口令；响应日志不得泄露。
        assertFalse(delivered.toString().contains(delivered.initialPassword()));
        // 覆写 toString 不改变 JSON 交付：接口仍一次性返回该口令。
        String json = tools.jackson.databind.json.JsonMapper.builder()
                .build()
                .writeValueAsString(delivered);
        assertTrue(json.contains(delivered.initialPassword()));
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
    @DisplayName("录入限管理员：创始人也不能录入")
    void createIsAdministratorOnly() {
        User founder = givenUser("founder", Position.FOUNDER);

        BusinessException ex = assertThrows(BusinessException.class,
                () -> userService.create(actor(founder), create("newbie", "员工")));

        assertEquals("FORBIDDEN", ex.code());
        assertEquals(403, ex.status());
        assertTrue(repository.findByUsername("newbie").isEmpty());
    }

    @Test
    @DisplayName("登录名重复：写入冲突，而不是校验失败")
    void duplicateUsernameIsConflict() {
        User admin = givenUser("root", Position.ADMIN);
        givenUser("taken", Position.STAFF);

        BusinessException ex = assertThrows(BusinessException.class,
                () -> userService.create(actor(admin), create("taken", "员工")));

        assertEquals("STATE_CONFLICT", ex.code());
        assertEquals(409, ex.status());
    }

    @Test
    @DisplayName("职位取值非法：指名字段且不保存")
    void invalidPositionIsValidationFailure() {
        User admin = givenUser("root", Position.ADMIN);

        BusinessException ex = assertThrows(BusinessException.class,
                () -> userService.create(actor(admin), create("newbie", "总经理")));

        assertEquals("VALIDATION_FAILED", ex.code());
        assertEquals(400, ex.status());
        assertTrue(ex.fields().containsKey("position"));
        assertTrue(repository.findByUsername("newbie").isEmpty());
    }

    @Test
    @DisplayName("年龄或 MBTI 非法：指名字段")
    void invalidAgeAndMbti() {
        User admin = givenUser("root", Position.ADMIN);

        BusinessException ageEx = assertThrows(BusinessException.class, () -> userService.create(actor(admin),
                new UserDtos.CreateRequest("newbie", "新同事", 999, "员工", null, null)));
        assertTrue(ageEx.fields().containsKey("age"));

        BusinessException mbtiEx = assertThrows(BusinessException.class, () -> userService.create(actor(admin),
                new UserDtos.CreateRequest("newbie", "新同事", 30, "员工", null, "INFPX")));
        assertTrue(mbtiEx.fields().containsKey("mbti"));
    }

    @Test
    @DisplayName("电话号码按文本保存：前导零与区号原样留下")
    void phoneStaysText() {
        User admin = givenUser("root", Position.ADMIN);

        UserDtos.InitialPasswordDelivered delivered = userService.create(actor(admin),
                new UserDtos.CreateRequest("newbie", "新同事", null, "员工", "0010-88886666", null));

        assertEquals("0010-88886666",
                repository.findById(delivered.userId()).orElseThrow().getPhone());
        assertEquals("0010-88886666", userService.detail(actor(admin), delivered.userId()).phone());
    }

    @Test
    @DisplayName("职位变更：管理员可改他人，非管理员改自己的职位被拦")
    void positionChangeRequiresAdmin() {
        User admin = givenUser("root", Position.ADMIN);
        User staff = givenUser("staff", Position.STAFF);
        User peer = givenUser("peer", Position.STAFF);

        userService.update(actor(admin), peer.getId(),
                new UserDtos.UpdateRequest("peer姓名", 30, "团队长", null, null));
        assertEquals(Position.TEAM_LEAD, repository.findById(peer.getId()).orElseThrow().getPosition());

        BusinessException ex = assertThrows(BusinessException.class, () -> userService.update(actor(staff),
                staff.getId(), new UserDtos.UpdateRequest("staff姓名", 30, "管理员", null, null)));
        assertEquals("FORBIDDEN", ex.code());
        assertEquals(Position.STAFF, repository.findById(staff.getId()).orElseThrow().getPosition());
    }

    @Test
    @DisplayName("变更他人资料：矩阵里 user 的 edit 对自己以外不放行")
    void updateOthersIsForbiddenForNonAdmin() {
        User staff = givenUser("staff", Position.STAFF);
        User peer = givenUser("peer", Position.STAFF);

        BusinessException ex = assertThrows(BusinessException.class, () -> userService.update(actor(staff),
                peer.getId(), new UserDtos.UpdateRequest("被改了", null, null, null, null)));

        assertEquals("FORBIDDEN", ex.code());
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
    @DisplayName("离职：置 DISABLED 且记录保留")
    void disableKeepsRecord() {
        User admin = givenUser("root", Position.ADMIN);
        User staff = givenUser("staff", Position.STAFF);

        userService.disable(actor(admin), staff.getId());

        User stored = repository.findById(staff.getId()).orElseThrow();
        assertEquals(AccountStatus.DISABLED, stored.getStatus());
        // 记录仍在表里。
        assertEquals(1, repository.findAll().stream()
                .filter(user -> user.getUsername().equals("staff")).count());
        // 停用同时撤销该用户的全部会话。
        assertTrue(revokedUserIds.contains(staff.getId()));
    }

    @Test
    @DisplayName("在岗人数排除已离职者；空集合返回零")
    void activeCountExcludesDisabled() {
        User admin = givenUser("root", Position.ADMIN);
        User staff = givenUser("staff", Position.STAFF);
        givenUser("left", Position.STAFF);

        assertEquals(3L, userService.activeCount(actor(admin)).activeCount());

        userService.disable(actor(admin), staff.getId());
        userService.disable(actor(admin), repository.findByUsername("left").orElseThrow().getId());

        assertEquals(1L, userService.activeCount(actor(admin)).activeCount());
    }

    @Test
    @DisplayName("列表：分页结束判据与稳定排序")
    void listPagingHasEndCriterion() {
        User admin = givenUser("root", Position.ADMIN);
        for (int i = 0; i < 4; i++) {
            givenUser("user" + i, Position.STAFF);
        }

        PageResult<UserDtos.Summary> first = userService.list(actor(admin), 0, 2, null);
        assertEquals(2, first.items().size());
        assertEquals(5, first.total());
        assertFalse(first.last());

        PageResult<UserDtos.Summary> last = userService.list(actor(admin), 2, 2, null);
        assertEquals(1, last.items().size());
        assertTrue(last.last());
        // 以主键兜底排序：两次请求顺序一致。
        assertEquals(userService.list(actor(admin), 0, 2, null).items().get(0).userId(),
                first.items().get(0).userId());
    }

    @Test
    @DisplayName("列表默认只看在岗，显式指定后可看到离职者")
    void listFiltersByStatus() {
        User admin = givenUser("root", Position.ADMIN);
        User left = givenUser("left", Position.STAFF);
        userService.disable(actor(admin), left.getId());

        assertTrue(userService.list(actor(admin), 0, 20, null).items().stream()
                .noneMatch(item -> item.username().equals("left")));
        assertEquals(1, userService.list(actor(admin), 0, 20, "DISABLED").items().size());
    }

    @Test
    @DisplayName("详情：目标不存在返回 NOT_FOUND，不返回空对象")
    void missingUserIsNotFound() {
        User admin = givenUser("root", Position.ADMIN);

        BusinessException ex = assertThrows(BusinessException.class,
                () -> userService.detail(actor(admin), 99999L));

        assertEquals("NOT_FOUND", ex.code());
    }

    @Test
    @DisplayName("查看他人资料：矩阵里 user 的 view 完全放行，任一职位都可查看")
    void anyoneCanViewAnotherProfile() {
        User staff = givenUser("staff", Position.STAFF);
        User peer = givenUser("peer", Position.STAFF);

        UserDtos.Detail detail = userService.detail(actor(staff), peer.getId());

        assertEquals(peer.getId(), detail.userId());
        assertEquals("peer", detail.username());
    }

    @Test
    @DisplayName("本人改密：核验当前口令后写新散列，旧口令失效并撤销全部会话")
    void changeOwnPasswordRevokesAllSessions() {
        User staff = givenUser("staff", Position.STAFF);

        userService.changeOwnPassword(actor(staff), "initial-password", "new-password-1");

        User stored = repository.findById(staff.getId()).orElseThrow();
        assertTrue(repository.passwordMatches(stored, "new-password-1"));
        assertFalse(repository.passwordMatches(stored, "initial-password"));
        assertEquals(List.of(staff.getId()), revokedUserIds);
    }

    @Test
    @DisplayName("本人改密失败：当前口令不变、不撤销会话")
    void failedPasswordChangeChangesNothing() {
        User staff = givenUser("staff", Position.STAFF);

        BusinessException error = assertThrows(BusinessException.class,
                () -> userService.changeOwnPassword(actor(staff), "wrong-password", "new-password-1"));

        assertEquals("UNAUTHENTICATED", error.code());
        assertTrue(repository.passwordMatches(
                repository.findById(staff.getId()).orElseThrow(), "initial-password"));
        assertTrue(revokedUserIds.isEmpty());
    }

    @Test
    @DisplayName("管理员重置他人密码：旧口令失效、新口令一次性交付并撤销目标全部会话")
    void resetPasswordRevokesTargetSessions() {
        User admin = givenUser("root", Position.ADMIN);
        User staff = givenUser("staff", Position.STAFF);

        UserDtos.InitialPasswordDelivered delivered =
                userService.resetPassword(actor(admin), staff.getId());

        User stored = repository.findById(staff.getId()).orElseThrow();
        assertTrue(repository.passwordMatches(stored, delivered.initialPassword()));
        assertFalse(repository.passwordMatches(stored, "initial-password"));
        assertEquals(List.of(staff.getId()), revokedUserIds);
    }
}
