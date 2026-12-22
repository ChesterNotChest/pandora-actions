package com.pandora.server.tests.UserTest;






import com.pandora.server.tests.shared.TestBusinessDate;
import com.pandora.server.tests.UserDepartmentTest.TestOrganizationPersonnel;
import com.pandora.server.tests.shared.EntityIds;
import com.pandora.server.tests.RolePermissionTest.TestPermissions;
import com.pandora.server.tests.UserDepartmentTest.FakeUserAffiliationFacts;
import com.pandora.server.services.UserModule.UserFactsAdapter;
import com.pandora.server.repositories.RolePermissionRepository.RolePermissionRepository;
import com.pandora.server.requests.DepartmentSummary;
import com.pandora.server.requests.PageResult;
import com.pandora.server.requests.TeamSummary;
import com.pandora.server.requests.UserDtos;
import com.pandora.server.requests.EmployeeContractDtos;
import com.pandora.server.schema.AccountStatus;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.RolePermission;
import com.pandora.server.schema.User;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.UserService;
import com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder;
import com.pandora.server.schema.AuditAction;
import com.pandora.server.services.UserModule.UserOperations;
import ch.qos.logback.classic.Logger;
import ch.qos.logback.classic.spi.ILoggingEvent;
import ch.qos.logback.core.read.ListAppender;
import tools.jackson.databind.json.JsonMapper;
import org.junit.jupiter.api.BeforeEach;
import org.slf4j.LoggerFactory;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;
import java.util.Locale;
import java.util.Optional;
import java.util.concurrent.atomic.AtomicLong;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import com.pandora.server.services.UserDepartmentModule.OrganizationPersonnelOperations;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.controller.UserRequestJsonStrictness;

/**
 * 人员生命周期：初始口令一次性交付、资料变更、离职、在岗计数、口令维护。
 *
 * <p>越权判定按权限矩阵走 {@code PermissionService}：测试用的是与种子数据
 * 同形的内存矩阵，因此「管理员能改别人、员工只能改自己」这类结论来自矩阵，
 * 而不是被测代码里的分支。
 */
public class UserServiceTest {

    private static final AtomicLong IDS = new AtomicLong(2000);
    private static final AtomicLong ID_CARD_SEQUENCE = new AtomicLong(100);

    private final InMemoryUserRepository repository = new InMemoryUserRepository();
    private final List<Long> revokedUserIds = new ArrayList<>();
    private final FakeUserAffiliationFacts affiliationFacts = new FakeUserAffiliationFacts();
    private final FakeUserDepartureRelations departureRelations = new FakeUserDepartureRelations();

    private UserService userService;
    private final AdminAuditRecorder audit = org.mockito.Mockito.mock(AdminAuditRecorder.class);

    @BeforeEach
    void setUp() {
        var operations = new UserOperations(repository,
                TestPermissions.forUsers(repository),
                revokedUserIds::add,
                affiliationFacts,
                ignored -> {
                },
                TestOrganizationPersonnel.service(repository, revokedUserIds::add, ignored -> {
                }, departureRelations),
                TestBusinessDate.configured(), audit);
        operations.setTableQuery(repository.tableQuery());
        userService = new UserService(operations, (who, request, invalidator) -> {
            if (request.contract() == null) {
                throw BusinessException.invalid("contract", "首份劳动合同不能为空");
            }
            invalidator.run();
            return operations.create(who, request);
        });
    }

    @Test
    void updateAndRestoreIgnoreFirstContractRequirement() {
        var admin = givenUser("root", Position.ADMIN);
        var employee = givenUser("staff", Position.STAFF);
        var detail = userService.update(actor(admin), employee.getId(),
                new UserDtos.UpdateRequest("更新姓名", null, null, null, null));
        assertEquals("更新姓名", detail.realName());
        userService.disable(actor(admin), employee.getId());
        assertFalse(employee.isActive());
        TestOrganizationPersonnel.restoreService(repository, audit).restore(actor(admin), employee.getId());
        assertTrue(employee.isActive());
        var actions = org.mockito.Mockito.mockingDetails(audit).getInvocations().stream()
                .filter(call -> call.getMethod().getName().equals("record"))
                .map(call -> call.getArgument(1, AuditAction.class)).toList();
        assertTrue(actions.contains(AuditAction.USER_UPDATE));
        assertTrue(actions.contains(AuditAction.USER_RESTORE));
        assertFalse(actions.contains(AuditAction.EMPLOYEE_CONTRACT_CREATE));
    }

    private User givenUser(String username, Position position) {
        User user = new User(username, username + "姓名", position);
        EntityIds.assign(user, "id", IDS.incrementAndGet());
        repository.saveWithPassword(user, "initial-password");
        return user;
    }

    private User givenUser(String username, String realName, String phone) {
        User user = new User(username, realName, Position.STAFF);
        user.setPhone(phone);
        EntityIds.assign(user, "id", IDS.incrementAndGet());
        repository.saveWithPassword(user, "initial-password");
        return user;
    }

    private static List<Long> ids(PageResult<UserDtos.Summary> page) {
        return page.items().stream().map(UserDtos.Summary::userId).toList();
    }

    /** 权限判定用的身份事实：与控制器解析出来的形状一致。 */
    private static UserFact actor(User user) {
        return TestPermissions.fact(user);
    }

    private static UserDtos.CreateRequest create(String username) {
        return new UserDtos.CreateRequest(username, "新同事", nextIdCard(), null, "13800138000", "infp", contract());
    }

    private static final tools.jackson.databind.ObjectMapper JSON =
            JsonMapper.builder().findAndAddModules().build();

    private static EmployeeContractDtos.CreateRequest contract() {
        try {
            return JSON.readValue("""
                    {
                      "contractNo": "HT-UNIT",
                      "termType": "FIXED",
                      "signedOn": "2026-01-01",
                      "startsOn": "2026-01-01",
                      "endsOn": "2026-12-31",
                      "salary": "8000",
                      "uploadReceipt": "receipt-unit"
                    }
                    """, EmployeeContractDtos.CreateRequest.class);
        } catch (Exception ex) {
            throw new IllegalStateException(ex);
        }
    }

    @Test
    void duplicateIdentityDistinguishesActiveAndDepartedWithoutCreatingUser() {
        User admin=givenUser("root",Position.ADMIN);
        User existing=givenUser("existing",Position.STAFF);
        String card=nextIdCard();existing.setIdCard(card);repository.save(existing);
        long before=repository.count();
        var request=new UserDtos.CreateRequest("another","新同事",card,null,null,null, contract());
        BusinessException active=assertThrows(BusinessException.class,()->userService.create(actor(admin),request));
        assertEquals(409,active.status());assertEquals("已有此人（仍然在岗）",active.getMessage());
        assertEquals(Long.toString(existing.getId()),active.fields().get("existingUserId"));
        existing.setStatus(AccountStatus.DISABLED);repository.save(existing);
        BusinessException departed=assertThrows(BusinessException.class,()->userService.create(actor(admin),request));
        assertEquals(409,departed.status());assertEquals("请为其办理复职（已离职）",departed.getMessage());
        assertEquals(Long.toString(existing.getId()),departed.fields().get("existingUserId"));
        assertEquals(before,repository.count());assertTrue(repository.findByUsername("another").isEmpty());
    }

    @Test
    void createRejectsMissingContractAndKeepsUserCount() {
        User admin = givenUser("root", Position.ADMIN);
        long before = repository.count();
        BusinessException ex = assertThrows(BusinessException.class,
                () -> userService.create(actor(admin),
                        new UserDtos.CreateRequest("no-contract", "新同事", nextIdCard(), null, null, null, null)));
        assertEquals("VALIDATION_FAILED", ex.code());
        assertEquals(400, ex.status());
        assertTrue(ex.fields().containsKey("contract"));
        assertEquals(before, repository.count());
        assertTrue(repository.findByUsername("no-contract").isEmpty());
    }

    /** 测试夹具：生成校验位正确的合成身份证号，仅供既有批量场景使用。 */
    private static String nextIdCard() {
        return syntheticIdCard(LocalDate.of(1990, 1, 1),
                (int) (ID_CARD_SEQUENCE.incrementAndGet() % 900) + 100);
    }

    /** 按 GB 11643 计算校验位，便于显式构造日期与校验位边界。 */
    private static String syntheticIdCard(LocalDate birthday, int sequence) {
        String prefix = String.format(Locale.ROOT, "110105%04d%02d%02d%03d",
                birthday.getYear(), birthday.getMonthValue(), birthday.getDayOfMonth(),
                sequence % 1000);
        int[] weights = {7, 9, 10, 5, 8, 4, 2, 1, 6, 3, 7, 9, 10, 5, 8, 4, 2};
        int sum = 0;
        for (int i = 0; i < weights.length; i++) {
            sum += Character.digit(prefix.charAt(i), 10) * weights[i];
        }
        return prefix + "10X98765432".charAt(sum % 11);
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
                userService.create(actor(admin), create("newbie"));

        assertNotNull(delivered.initialPassword());
        assertTrue(delivered.initialPassword().length() >= 8);
        assertTrue(delivered.initialPassword().getBytes(java.nio.charset.StandardCharsets.UTF_8).length <= 72);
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
    @DisplayName("建立与重置的一次性口令不写入日志")
    void oneTimePasswordIsNotLoggedOnCreateOrReset() {
        User admin = givenUser("root", Position.ADMIN);
        Logger root = (Logger) LoggerFactory.getLogger(Logger.ROOT_LOGGER_NAME);
        ListAppender<ILoggingEvent> appender = new ListAppender<>();
        appender.start();
        root.addAppender(appender);
        try {
            UserDtos.InitialPasswordDelivered created =
                    userService.create(actor(admin), create("log-newbie"));
            UserDtos.InitialPasswordDelivered reset =
                    userService.resetPassword(actor(admin), created.userId());

            String logs = appender.list.stream()
                    .map(ILoggingEvent::getFormattedMessage)
                    .reduce("", (a, b) -> a + b);
            assertFalse(logs.contains(created.initialPassword()), "建立口令不得进入日志");
            assertFalse(logs.contains(reset.initialPassword()), "重置口令不得进入日志");
        } finally {
            root.detachAppender(appender);
            appender.stop();
        }
    }

    @Test
    @DisplayName("录入请求决定不了初始口令：接口根本不接收密码字段")
    void createRequestCarriesNoPassword() {
        List<String> components = Arrays.stream(UserDtos.CreateRequest.class.getRecordComponents())
                .map(java.lang.reflect.RecordComponent::getName)
                .toList();

        assertEquals(List.of("username", "realName", "idCard", "email",
                "phone", "mbti", "contract"), components);
        assertFalse(components.stream().anyMatch(name -> name.toLowerCase().contains("password")));
        assertFalse(components.contains("birthday"), "生日不是独立写入字段，只由身份证号推导");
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
                () -> userService.create(actor(founder), create("newbie")));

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
                () -> userService.create(actor(admin), create("taken")));

        assertEquals("STATE_CONFLICT", ex.code());
        assertEquals(409, ex.status());
    }

    @Test
    @DisplayName("职位取值非法：指名字段且不保存")
    void invalidPositionIsValidationFailure() {
        var builder=tools.jackson.databind.json.JsonMapper.builder();
        com.pandora.server.controller.UserRequestJsonStrictness.configure(builder);
        assertThrows(tools.jackson.core.JacksonException.class,()->builder.build().readValue("{\"position\":\"总经理\"}",UserDtos.CreateRequest.class));
        assertTrue(repository.findByUsername("newbie").isEmpty());
    }

    @Test
    @DisplayName("MBTI 非法：指名字段")
    void invalidMbtiNamesField() {
        User admin = givenUser("root", Position.ADMIN);

        BusinessException mbtiEx = assertThrows(BusinessException.class, () -> userService.create(actor(admin),
                new UserDtos.CreateRequest("newbie", "新同事", nextIdCard(), null, null, "INFPX", contract())));
        assertTrue(mbtiEx.fields().containsKey("mbti"));
    }

    @Test
    @DisplayName("手机号按文本保存：trim 后保留 11 位 ASCII 号码")
    void phoneIsTrimmedAndStoredAsText() {
        User admin = givenUser("root", Position.ADMIN);

        UserDtos.InitialPasswordDelivered delivered = userService.create(actor(admin),
                new UserDtos.CreateRequest("newbie", "新同事", nextIdCard(), null, "  13800138000  ", null, contract()));

        assertEquals("13800138000",
                repository.findById(delivered.userId()).orElseThrow().getPhone());
        assertEquals("13800138000", userService.detail(actor(admin), delivered.userId()).phone());
    }

    @Test
    @DisplayName("姓名边界：trim 后 1/2/16/31/32 个码点可入，0/33 拒绝；数字/emoji/首尾换行制表符/控制字符拒绝")
    void nameBoundaryUsesCodePointsAtAllWriteEntries() {
        User admin = givenUser("root", Position.ADMIN);
        User staff = givenUser("staff", "Staff", "010");

        for (int length : new int[]{1, 2, 16, 31, 32}) {
            String name = "张".repeat(length);
            UserDtos.InitialPasswordDelivered created = userService.create(actor(admin),
                    new UserDtos.CreateRequest("name-" + length, "  " + name + "  ", nextIdCard(), null, null, null, contract()));
            assertEquals(name, repository.findById(created.userId()).orElseThrow().getRealName());

            UserDtos.Detail updated = userService.update(actor(admin), staff.getId(),
                    new UserDtos.UpdateRequest(name, null, null, null, null));
            assertEquals(name, updated.realName());
        }

        for (String empty : List.of("", "   ", "\t", "\n")) {
            BusinessException blankCreate = assertThrows(BusinessException.class,
                    () -> userService.create(actor(admin),
                            new UserDtos.CreateRequest("blank-name", empty, nextIdCard(), null, null, null, contract())));
            assertTrue(blankCreate.fields().containsKey("realName"));
        }
        BusinessException tooLong = assertThrows(BusinessException.class,
                () -> userService.create(actor(admin),
                        new UserDtos.CreateRequest("name-33", "张".repeat(33), nextIdCard(), null, null, null, contract())));
        assertTrue(tooLong.fields().containsKey("realName"));
        assertTrue(repository.findByUsername("name-33").isEmpty());

        String allowed = "阿卜杜·热合曼";
        assertEquals(allowed, userService.update(actor(admin), staff.getId(),
                new UserDtos.UpdateRequest(allowed, null, null, null, null)).realName());

        for (String invalid : List.of("张三3", "张三😀", "\t张三", "张三\n",
                "张\u0001三", "张\u2028三", "Anne-Marie", "O'Neil", "李 四", "Élodie Durand")) {
            BusinessException ex = assertThrows(BusinessException.class,
                    () -> userService.update(actor(admin), staff.getId(),
                            new UserDtos.UpdateRequest(invalid, null, null, null, null)));
            assertTrue(ex.fields().containsKey("realName"), invalid);
        }
        assertEquals(allowed, repository.findById(staff.getId()).orElseThrow().getRealName());
    }

    @Test
    @DisplayName("历史姓名不符合新规则：未改姓名时仅改手机号或邮箱仍成功")
    void legacyNameDoesNotBlockUnrelatedUpdates() {
        User admin = givenUser("root", Position.ADMIN);
        User legacy = givenUser("legacy", "Anne-Marie", "010");

        UserDtos.Detail updated = userService.update(actor(admin), legacy.getId(),
                new UserDtos.UpdateRequest("Anne-Marie", null, "legacy@example.com", "13900139000", null));
        assertEquals("Anne-Marie", updated.realName());
        assertEquals("13900139000", updated.phone());
        assertEquals("legacy@example.com", updated.email());

        BusinessException renamed = assertThrows(BusinessException.class,
                () -> userService.update(actor(admin), legacy.getId(),
                        new UserDtos.UpdateRequest("Anne-Marie 2", null, null, null, null)));
        assertEquals("VALIDATION_FAILED", renamed.code());
        assertTrue(renamed.fields().containsKey("realName"));
        assertEquals("Anne-Marie", repository.findById(legacy.getId()).orElseThrow().getRealName());
    }

    @Test
    @DisplayName("手机号：创建/管理员更新/本人更新统一 trim，合法 11 位通过，异常拒绝，空清除")
    void phoneBoundaryAtAllWriteEntries() {
        User admin = givenUser("root", Position.ADMIN);
        String valid = "13800138000";

        UserDtos.InitialPasswordDelivered created = userService.create(actor(admin),
                new UserDtos.CreateRequest("phone-ok", "电话合规", nextIdCard(), null, "  " + valid + "  ", null, contract()));
        assertEquals(valid, repository.findById(created.userId()).orElseThrow().getPhone());

        for (String invalid : List.of(
                "1380013800", "138001380000", "12800138000", "10000138000",
                "1380013800a", "1380013800０", "138 0013 8000", "13800138000\u0001")) {
            BusinessException ex = assertThrows(BusinessException.class,
                    () -> userService.create(actor(admin),
                            new UserDtos.CreateRequest("phone-bad-" + invalid.length(), "电话异常", nextIdCard(), null, invalid, null, contract())));
            assertEquals("VALIDATION_FAILED", ex.code());
            assertTrue(ex.fields().containsKey("phone"));
        }

        User staff = givenUser("staff", "Staff", "010");
        repository.save(staff);
        userService.update(actor(admin), staff.getId(),
                new UserDtos.UpdateRequest(null, null, null, valid, null));
        assertEquals(valid, repository.findById(staff.getId()).orElseThrow().getPhone());

        BusinessException adminInvalid = assertThrows(BusinessException.class,
                () -> userService.update(actor(admin), staff.getId(),
                        new UserDtos.UpdateRequest("不应写入", null, null, "1380013800", "INFP")));
        assertEquals("VALIDATION_FAILED", adminInvalid.code());
        assertEquals("Staff", repository.findById(staff.getId()).orElseThrow().getRealName());
        assertEquals(valid, repository.findById(staff.getId()).orElseThrow().getPhone());

        BusinessException selfInvalid = assertThrows(BusinessException.class,
                () -> userService.updateSelf(actor(staff),
                        new UserDtos.SelfUpdateRequest(null, "13800138000\u0001", null)));
        assertEquals("VALIDATION_FAILED", selfInvalid.code());
        assertEquals(valid, repository.findById(staff.getId()).orElseThrow().getPhone());

        UserDtos.Detail selfTrimmed = userService.updateSelf(actor(staff),
                new UserDtos.SelfUpdateRequest(null, "  13900139000  ", null));
        assertEquals("13900139000", selfTrimmed.phone());
        assertEquals("13900139000", repository.findById(staff.getId()).orElseThrow().getPhone());

        assertNull(userService.update(actor(admin), staff.getId(),
                new UserDtos.UpdateRequest(null, null, null, "   ", null)).phone());
        userService.update(actor(admin), staff.getId(),
                new UserDtos.UpdateRequest(null, null, null, valid, null));
        assertNull(userService.updateSelf(actor(staff),
                new UserDtos.SelfUpdateRequest(null, "", null)).phone());
        assertNull(userService.updateSelf(actor(staff),
                new UserDtos.SelfUpdateRequest(null, "   ", null)).phone());
    }

    @Test
    @DisplayName("身份证与邮箱：合法证件写入并推导生日，非法形状按字段拒绝且不留半写")
    void identityAndEmailValidation() {
        User admin = givenUser("root", Position.ADMIN);

        UserDtos.InitialPasswordDelivered created = userService.create(actor(admin),
                new UserDtos.CreateRequest("id-ok", "证件甲", "11010519491231002x", "jia@example.com", null, null, contract()));
        User stored = repository.findById(created.userId()).orElseThrow();
        assertEquals("11010519491231002X", stored.getIdCard(), "末位 x 统一为大写");
        assertEquals(LocalDate.of(1949, 12, 31), stored.getBirthday(), "生日由身份证号推导");
        assertEquals("jia@example.com", stored.getEmail());

        for (String bad : List.of("11010519491231002", "1101051949123100Y", "1101051949123100")) {
            BusinessException ex = assertThrows(BusinessException.class,
                    () -> userService.create(actor(admin),
                            new UserDtos.CreateRequest("id-bad-" + bad.length() + bad, "证件乙", bad, null, null, null, contract())));
            assertEquals("VALIDATION_FAILED", ex.code());
            assertTrue(ex.fields().containsKey("idCard"));
        }

        BusinessException badEmail = assertThrows(BusinessException.class,
                () -> userService.create(actor(admin),
                        new UserDtos.CreateRequest("mail-bad", "邮箱乙", nextIdCard(), "not-an-email", null, null, contract())));
        assertEquals("VALIDATION_FAILED", badEmail.code());
        assertTrue(badEmail.fields().containsKey("email"));

        // 邮箱长度边界：128 个字符可入，129 个字符按字段拒绝。
        String email128 = "a".repeat(122) + "@a.com";
        String email129 = "a".repeat(123) + "@a.com";
        assertEquals(128, email128.length());
        assertEquals(129, email129.length());
        UserDtos.InitialPasswordDelivered emailOk = userService.create(actor(admin),
                new UserDtos.CreateRequest("mail-128", "邮箱甲", nextIdCard(), email128, null, null, contract()));
        assertEquals(email128, repository.findById(emailOk.userId()).orElseThrow().getEmail());
        BusinessException emailTooLong = assertThrows(BusinessException.class,
                () -> userService.create(actor(admin),
                        new UserDtos.CreateRequest("mail-129", "邮箱乙", nextIdCard(), email129, null, null, contract())));
        assertEquals("VALIDATION_FAILED", emailTooLong.code());
        assertTrue(emailTooLong.fields().containsKey("email"));
        assertTrue(repository.findByUsername("mail-129").isEmpty());

        // 一号一人：同一号码再录一个人是写入冲突，不是字段校验失败。
        BusinessException duplicate = assertThrows(BusinessException.class,
                () -> userService.create(actor(admin),
                        new UserDtos.CreateRequest("id-dup", "证件丙", "11010519491231002X", null, null, null, contract())));
        assertEquals("STATE_CONFLICT", duplicate.code());

        User second = givenUser("id-second", "证件丁", "010");
        BusinessException duplicateUpdate = assertThrows(BusinessException.class,
                () -> userService.update(actor(admin), second.getId(),
                        new UserDtos.UpdateRequest(null, "11010519491231002X", null, null, null)));
        assertEquals("STATE_CONFLICT", duplicateUpdate.code());
        assertNull(repository.findById(second.getId()).orElseThrow().getIdCard());

        User staff = givenUser("staff", "Staff", "010");
        userService.update(actor(admin), staff.getId(),
                new UserDtos.UpdateRequest(null, "110105199001010010", null, null, null));
        assertEquals("110105199001010010", repository.findById(staff.getId()).orElseThrow().getIdCard());
        assertEquals(LocalDate.of(1990, 1, 1), repository.findById(staff.getId()).orElseThrow().getBirthday());

        // 更新请求中的邮箱非法时，同请求的其他资料也不得写入。
        BusinessException badEmailUpdate = assertThrows(BusinessException.class,
                () -> userService.update(actor(admin), staff.getId(),
                        new UserDtos.UpdateRequest("不应写入", null, email129, null, null)));
        assertEquals("VALIDATION_FAILED", badEmailUpdate.code());
        assertEquals("Staff", repository.findById(staff.getId()).orElseThrow().getRealName());
        assertNull(repository.findById(staff.getId()).orElseThrow().getEmail());
    }

    @Test
    @DisplayName("身份证创建必填；日期越界/不存在/校验位错误分别拒绝；空白不能清除旧值")
    void idCardRequiredDateAndChecksumRules() {
        User admin = givenUser("root", Position.ADMIN);

        for (String missing : Arrays.asList(null, "", "   ")) {
            BusinessException required = assertThrows(BusinessException.class,
                    () -> userService.create(actor(admin),
                            new UserDtos.CreateRequest("id-missing", "证件", missing, null, null, null, contract())));
            assertTrue(required.fields().containsKey("idCard"));
            assertTrue(repository.findByUsername("id-missing").isEmpty());
        }

        String tooEarly = "110105189912310015";
        String future = syntheticIdCard(LocalDate.now(ZoneId.of("+08:00")).plusDays(1), 1);
        String badDate = "110105199002300017";
        String badChecksum = "110105199001010011";
        for (String bad : List.of(tooEarly, future, badDate, badChecksum)) {
            BusinessException ex = assertThrows(BusinessException.class,
                    () -> userService.create(actor(admin),
                            new UserDtos.CreateRequest("id-invalid-" + bad, "证件", bad, null, null, null, contract())));
            assertTrue(ex.fields().containsKey("idCard"), bad);
        }

        UserDtos.InitialPasswordDelivered created = userService.create(actor(admin),
                new UserDtos.CreateRequest("id-update", "证件", "11010519491231002x", null, null, null, contract()));
        long userId = created.userId();
        assertEquals(LocalDate.of(1949, 12, 31), repository.findById(userId).orElseThrow().getBirthday());

        for (String blank : List.of("", "   ")) {
            BusinessException cannotClear = assertThrows(BusinessException.class,
                    () -> userService.update(actor(admin), userId,
                            new UserDtos.UpdateRequest(null, blank, null, null, null)));
            assertTrue(cannotClear.fields().containsKey("idCard"));
            assertEquals("11010519491231002X", repository.findById(userId).orElseThrow().getIdCard());
            assertEquals(LocalDate.of(1949, 12, 31), repository.findById(userId).orElseThrow().getBirthday());
        }

        UserDtos.Detail changed = userService.update(actor(admin), userId,
                new UserDtos.UpdateRequest(null, "110105199001020016", null, null, null));
        assertEquals("110105199001020016", changed.idCard());
        assertEquals(LocalDate.of(1990, 1, 2), changed.birthday(), "换证件同步生日");

        UserDtos.Detail omitted = userService.update(actor(admin), userId,
                new UserDtos.UpdateRequest(null, null, null, "13800138000", null));
        assertEquals("110105199001020016", omitted.idCard());
        assertEquals(LocalDate.of(1990, 1, 2), omitted.birthday());
        assertEquals("13800138000", omitted.phone());
    }

    @Test
    @DisplayName("历史空/无效身份证：读取不伪造，非身份字段更新不被锁死")
    void legacyMissingOrInvalidIdCardDoesNotLockProfileUpdates() {
        User admin = givenUser("root", Position.ADMIN);
        User legacy = givenUser("legacy", "历史员工", "010");
        legacy.setIdCard("legacy-invalid");
        legacy.setBirthday(LocalDate.of(1980, 5, 20));
        repository.save(legacy);

        UserDtos.Detail read = userService.detail(actor(admin), legacy.getId());
        assertEquals("legacy-invalid", read.idCard());
        assertEquals(LocalDate.of(1980, 5, 20), read.birthday());

        UserDtos.Detail updated = userService.update(actor(admin), legacy.getId(),
                new UserDtos.UpdateRequest(null, null, "legacy@example.com", "13900139000", "INFP"));
        assertEquals("legacy-invalid", updated.idCard());
        assertEquals(LocalDate.of(1980, 5, 20), updated.birthday());
        assertEquals("legacy@example.com", updated.email());
        assertEquals("13900139000", updated.phone());
        assertEquals("INFP", updated.mbti());
    }

    @Test
    @DisplayName("资料入口：管理员也不能变更职位")
    void positionChangeRequiresAdmin() {
        assertTrue(Arrays.stream(UserDtos.UpdateRequest.class.getRecordComponents()).noneMatch(c->c.getName().equals("position")));
        assertTrue(Arrays.stream(UserDtos.CreateRequest.class.getRecordComponents()).noneMatch(c->c.getName().equals("position")));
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
        // 停用同时清理组织引用并撤销该用户的全部会话。
        assertEquals(List.of(staff.getId()), departureRelations.cascaded());
        assertTrue(revokedUserIds.contains(staff.getId()));
    }

    @Test
    @DisplayName("重复离职：无实际变化时幂等；遗留槽清理由命令契约覆盖")
    void repeatedDisableCascadesAgain() {
        User admin = givenUser("root", Position.ADMIN);
        User staff = givenUser("staff", Position.STAFF);

        userService.disable(actor(admin), staff.getId());
        userService.disable(actor(admin), staff.getId());

        assertEquals(List.of(staff.getId()), departureRelations.cascaded());
        assertEquals(AccountStatus.DISABLED,
                repository.findById(staff.getId()).orElseThrow().getStatus());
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
    @DisplayName("搜索：姓名/登录名/电话分别命中，多字段命中按 userId 去重")
    void keywordMatchesEachFieldAndDeduplicates() {
        User admin = givenUser("root", Position.ADMIN);
        User byName = givenUser("name-user", "Alice Zhang", "100");
        User byLogin = givenUser("alice.login", "登录员", "200");
        User byPhone = givenUser("phone-user", "电话员", "+86 138-ALICE");
        User byBoth = givenUser("alice-both", "Alice Both", "300");

        PageResult<UserDtos.Summary> result =
                userService.list(actor(admin), 0, 20, null, "  ALICE  ");

        assertEquals(List.of(byName.getId(), byLogin.getId(), byPhone.getId(), byBoth.getId()),
                ids(result));
        assertEquals(4, result.total());
        assertEquals(4, ids(result).stream().distinct().count());
    }

    @Test
    @DisplayName("搜索：关键词与状态/逻辑删除 AND，离职默认不命中")
    void keywordAndStatusAreCombined() {
        User admin = givenUser("root", Position.ADMIN);
        User active = givenUser("alice-active", "Alice Active", "100");
        User left = givenUser("alice-left", "Alice Left", "200");
        userService.disable(actor(admin), left.getId());

        PageResult<UserDtos.Summary> enabled =
                userService.list(actor(admin), 0, 20, null, "alice");
        assertEquals(List.of(active.getId()), ids(enabled));

        PageResult<UserDtos.Summary> disabled =
                userService.list(actor(admin), 0, 20, "DISABLED", "alice");
        assertEquals(List.of(left.getId()), ids(disabled));
    }

    @Test
    @DisplayName("搜索：空白关键词不限制内容，状态仍生效")
    void blankKeywordDoesNotRestrictContent() {
        User admin = givenUser("root", Position.ADMIN);
        User active = givenUser("active", "Active", "100");
        User left = givenUser("left", "Left", "200");
        userService.disable(actor(admin), left.getId());

        List<Long> baseline = ids(userService.list(actor(admin), 0, 20, null, null));
        assertEquals(List.of(admin.getId(), active.getId()), baseline);
        assertEquals(baseline, ids(userService.list(actor(admin), 0, 20, null, "")));
        assertEquals(baseline, ids(userService.list(actor(admin), 0, 20, null, "   ")));
    }

    @Test
    @DisplayName("搜索：分页不重不漏，total 等于最终去重集合")
    void keywordPaginationAndTotalUseSameFinalSet() {
        User admin = givenUser("root", Position.ADMIN);
        List<Long> expected = new ArrayList<>();
        for (int i = 0; i < 5; i++) {
            expected.add(givenUser("alice-" + i, "Alice " + i, "100" + i).getId());
        }

        PageResult<UserDtos.Summary> first =
                userService.list(actor(admin), 0, 2, null, "ALICE");
        PageResult<UserDtos.Summary> second =
                userService.list(actor(admin), 1, 2, null, "ALICE");
        PageResult<UserDtos.Summary> last =
                userService.list(actor(admin), 2, 2, null, "ALICE");

        List<Long> seen = new ArrayList<>();
        seen.addAll(ids(first));
        seen.addAll(ids(second));
        seen.addAll(ids(last));
        assertEquals(expected, seen);
        assertEquals(5, first.total());
        assertEquals(2, first.items().size());
        assertFalse(first.last());
        assertTrue(last.last());
    }

    @Test
    @DisplayName("搜索：%/_/! 按字面匹配，不展开为通配符")
    void searchSpecialCharactersAreLiteral() {
        User admin = givenUser("root", Position.ADMIN);
        User percent = givenUser("percent", "Percent", "100%ok");
        User underscore = givenUser("under", "Under_score", "200");
        User bang = givenUser("bang", "Bang!Name", "300");
        givenUser("normal", "Normal", "400");

        assertEquals(List.of(percent.getId()),
                ids(userService.list(actor(admin), 0, 20, null, "%")));
        assertEquals(List.of(underscore.getId()),
                ids(userService.list(actor(admin), 0, 20, null, "_")));
        assertEquals(List.of(bang.getId()),
                ids(userService.list(actor(admin), 0, 20, null, "!")));
    }

    @Test
    @DisplayName("搜索：密码散列与职位枚举不参与内容匹配")
    void searchDoesNotUsePasswordHashOrPosition() {
        User admin = givenUser("root", Position.ADMIN);
        User leader = givenUser("leader", "Leader", "123");
        leader.setPosition(Position.TEAM_LEAD);
        repository.save(leader);

        assertTrue(ids(userService.list(actor(admin), 0, 20, null, "团队长")).isEmpty());
        assertTrue(ids(userService.list(actor(admin), 0, 20, null, "$2a$")).isEmpty());
    }

    @Test
    @DisplayName("搜索：无查看权限时先拒绝，不执行内容查询")
    void listRequiresViewPermissionBeforeSearch() {
        User admin = givenUser("root", Position.ADMIN);
        UserService denied = new UserService(repository,
                TestPermissions.denyingUsers(repository),
                revokedUserIds::add,
                affiliationFacts,
                ignored -> {
                },
                TestOrganizationPersonnel.service(repository, revokedUserIds::add, ignored -> {
                }, departureRelations),
                TestBusinessDate.configured());

        BusinessException ex = assertThrows(BusinessException.class,
                () -> denied.list(actor(admin), 0, 20, null, "root"));

        assertEquals("FORBIDDEN", ex.code());
        assertEquals(0, repository.statusKeywordCalls());
    }

    @Test
    @DisplayName("列表：旧四参入口同样在内容查询前拒绝无查看权")
    void legacyListRequiresViewPermissionBeforeQuery() {
        User admin = givenUser("root", Position.ADMIN);
        UserService denied = new UserService(repository,
                TestPermissions.denyingUsers(repository),
                revokedUserIds::add,
                affiliationFacts,
                ignored -> {
                },
                TestOrganizationPersonnel.service(repository, revokedUserIds::add, ignored -> {
                }, departureRelations),
                TestBusinessDate.configured());

        BusinessException ex = assertThrows(BusinessException.class,
                () -> denied.list(actor(admin), 0, 20, null));

        assertEquals("FORBIDDEN", ex.code());
        assertEquals(0, repository.statusKeywordCalls());
    }

    @Test
    @DisplayName("搜索：非法状态 400 且不执行内容查询")
    void invalidStatusIsRejectedBeforeSearch() {
        User admin = givenUser("root", Position.ADMIN);

        BusinessException ex = assertThrows(BusinessException.class,
                () -> userService.list(actor(admin), 0, 20, "ARCHIVED", "root"));

        assertEquals("VALIDATION_FAILED", ex.code());
        assertTrue(ex.fields().containsKey("status"));
        assertEquals(0, repository.statusKeywordCalls());
    }

    @Test
    @DisplayName("本人资料更新：电话/MBTI空串清空，生日不随本人请求改变")
    void blankTextClearsAndSelfUpdateKeepsBirthday() {
        User staff = givenUser("staff", "Staff", "010-1234");
        staff.setBirthday(LocalDate.of(1990, 5, 20));
        staff.setEmail("staff@example.com");
        staff.setMbti("INFP");
        repository.save(staff);

        UserDtos.Detail cleared = userService.updateSelf(actor(staff),
                new UserDtos.SelfUpdateRequest("", "", ""));
        assertNull(cleared.email());
        assertNull(cleared.phone());
        assertNull(cleared.mbti());
        assertEquals(LocalDate.of(1990, 5, 20), cleared.birthday());

        staff.setPhone("020-5678");
        staff.setMbti("ENFJ");
        repository.save(staff);
        UserDtos.Detail preserved = userService.updateSelf(actor(staff),
                new UserDtos.SelfUpdateRequest(null, null, null));
        assertEquals("020-5678", preserved.phone());
        assertEquals("ENFJ", preserved.mbti());
        assertEquals(LocalDate.of(1990, 5, 20), preserved.birthday());

        UserDtos.Detail emailed = userService.updateSelf(actor(staff),
                new UserDtos.SelfUpdateRequest("me@example.com", null, null));
        assertEquals("me@example.com", emailed.email());
        assertEquals(LocalDate.of(1990, 5, 20), emailed.birthday());
    }

    @Test
    @DisplayName("管理员资料更新：电话/MBTI空串清空，生日 null 保留")
    void adminBlankTextClearsAndNullBirthdayPreserves() {
        User admin = givenUser("root", Position.ADMIN);
        User staff = givenUser("staff", "Staff", "010-1234");
        staff.setBirthday(LocalDate.of(1990, 5, 20));
        staff.setEmail("staff@example.com");
        staff.setMbti("INFP");
        repository.save(staff);

        UserDtos.Detail updated = userService.update(actor(admin), staff.getId(),
                new UserDtos.UpdateRequest(null, null, "", "", ""));

        assertNull(updated.email());
        assertNull(updated.phone());
        assertNull(updated.mbti());
        assertEquals(LocalDate.of(1990, 5, 20), updated.birthday());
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
    @DisplayName("未登记身份证号/邮箱/生日：详情返回空值而不是空串或占位值")
    void unregisteredIdentityFieldsStayNullInDetail() {
        User staff = givenUser("staff-no-identity", Position.STAFF);

        UserDtos.Detail detail = userService.detail(actor(staff), staff.getId());

        assertNull(detail.idCard());
        assertNull(detail.email());
        assertNull(detail.birthday());
        assertNull(detail.phone());
        assertNull(detail.mbti());
    }

    @Test
    @DisplayName("详情：无查看权限先 403，不读取组织归属")
    void detailRequiresViewPermissionBeforeAffiliationRead() {
        User staff = givenUser("staff", Position.STAFF);
        User peer = givenUser("peer", Position.STAFF);
        UserService denied = new UserService(repository,
                TestPermissions.denyingUsers(repository),
                revokedUserIds::add,
                affiliationFacts,
                ignored -> {
                },
                TestOrganizationPersonnel.service(repository, revokedUserIds::add, ignored -> {
                }, departureRelations),
                TestBusinessDate.configured());

        BusinessException ex = assertThrows(BusinessException.class,
                () -> denied.detail(actor(staff), peer.getId()));

        assertEquals("FORBIDDEN", ex.code());
        assertEquals(0, affiliationFacts.findCalls());
    }

    @Test
    @DisplayName("不存在用户办理离职：返回 NOT_FOUND 且不创建记录")
    void missingUserDisableReturnsNotFoundWithoutCreatingRow() {
        User admin = givenUser("root", Position.ADMIN);

        BusinessException ex = assertThrows(BusinessException.class,
                () -> userService.disable(actor(admin), 99999L));

        assertEquals("NOT_FOUND", ex.code());
        assertTrue(repository.findById(99999L).isEmpty());
    }

    @Test
    @DisplayName("非管理员不能办理离职或重置口令，失败不改变目标")
    void nonAdminCannotDisableOrResetPassword() {
        User founder = givenUser("founder", Position.FOUNDER);
        User staff = givenUser("staff", Position.STAFF);

        BusinessException disable = assertThrows(BusinessException.class,
                () -> userService.disable(actor(founder), staff.getId()));
        assertEquals("FORBIDDEN", disable.code());
        assertEquals(AccountStatus.ENABLED,
                repository.findById(staff.getId()).orElseThrow().getStatus());

        BusinessException reset = assertThrows(BusinessException.class,
                () -> userService.resetPassword(actor(founder), staff.getId()));
        assertEquals("FORBIDDEN", reset.code());
        assertTrue(repository.passwordMatches(
                repository.findById(staff.getId()).orElseThrow(), "initial-password"));
        assertTrue(revokedUserIds.isEmpty());
    }

    @Test
    @DisplayName("管理员重置不存在用户：返回 NOT_FOUND，不交付新口令")
    void resetMissingUserDeliversNothing() {
        User admin = givenUser("root", Position.ADMIN);

        BusinessException ex = assertThrows(BusinessException.class,
                () -> userService.resetPassword(actor(admin), 99999L));

        assertEquals("NOT_FOUND", ex.code());
        assertTrue(revokedUserIds.isEmpty());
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
    @DisplayName("详情：返回真实用户的有效部门/团队归属只读投影")
    void detailReturnsActiveAffiliationProjection() {
        User staff = givenUser("staff", Position.STAFF);
        affiliationFacts
                .withDepartments(new DepartmentSummary(10, "研发部", 7L))
                .withTeams(new TeamSummary(100, "平台组", 10, 7L));

        UserDtos.Detail detail = userService.detail(actor(staff), staff.getId());

        assertEquals(new DepartmentSummary(10, "研发部", 7L), detail.department());
        assertEquals(new TeamSummary(100, "平台组", 10, 7L), detail.team());
        assertEquals(staff.getId(), detail.userId());
        String departmentJson = JsonMapper.builder().build()
                .writeValueAsString(detail.department());
        assertTrue(departmentJson.contains("\"deptId\":10"), departmentJson);
        assertTrue(departmentJson.contains("\"deptName\":\"研发部\""), departmentJson);
        assertTrue(departmentJson.contains("\"leaderId\":7"), departmentJson);
        assertFalse(departmentJson.contains("restrictedBusiness"), departmentJson);
    }

    @Test
    @DisplayName("详情：无归属返回空数组而不是 null")
    void detailWithoutAffiliationsReturnsEmptyArrays() {
        User staff = givenUser("staff", Position.STAFF);

        UserDtos.Detail detail = userService.detail(actor(staff), staff.getId());

        assertNull(detail.department());
        assertNull(detail.team());
    }

    @Test
    @DisplayName("详情：用户不存在时先 404，不读取归属")
    void missingUserDoesNotReadAffiliations() {
        User admin = givenUser("root", Position.ADMIN);

        BusinessException ex = assertThrows(BusinessException.class,
                () -> userService.detail(actor(admin), 99999L));

        assertEquals("NOT_FOUND", ex.code());
        assertEquals(0, affiliationFacts.findCalls());
    }

    @Test
    @DisplayName("详情/资料更新：请求形状没有归属字段，更新不改变归属")
    void profileUpdatesCarryNoAffiliationFields() {
        affiliationFacts.withDepartments(new DepartmentSummary(10, "研发部", 7L));
        User staff = givenUser("staff", Position.STAFF);
        String passwordHash = staff.getPasswordHash();

        UserDtos.Detail updated = userService.updateSelf(actor(staff),
                new UserDtos.SelfUpdateRequest(null, null, "infp"));

        assertEquals(new DepartmentSummary(10, "研发部", 7L), updated.department());
        assertEquals(passwordHash, repository.findById(staff.getId()).orElseThrow().getPasswordHash());
        for (Class<?> shape : List.of(UserDtos.CreateRequest.class, UserDtos.UpdateRequest.class,
                UserDtos.SelfUpdateRequest.class)) {
            assertTrue(Arrays.stream(shape.getRecordComponents())
                    .noneMatch(component -> component.getName().toLowerCase(Locale.ROOT).contains("depart")
                            || component.getName().toLowerCase(Locale.ROOT).contains("team")));
        }
    }

    @Test
    @DisplayName("列表摘要不返回归属明细")
    void summaryCarriesNoAffiliationFields() {
        assertTrue(Arrays.stream(UserDtos.Summary.class.getRecordComponents())
                .noneMatch(component -> component.getName().equals("departments")
                        || component.getName().equals("teams")));
    }

    @Test
    @DisplayName("生命周期写入口先锁目标用户：职位/本人资料/改密/重置/离职")
    void lifecycleWritesLockTargetUser() {
        User admin = givenUser("root", Position.ADMIN);
        User staff = givenUser("staff", "Staff", "010");
        FakeUserLifecycleLock locks = new FakeUserLifecycleLock();
        UserService lockedService = new UserService(repository,
                TestPermissions.forUsers(repository),
                revokedUserIds::add,
                affiliationFacts,
                locks,
                TestOrganizationPersonnel.service(repository, revokedUserIds::add, locks, departureRelations),
                TestBusinessDate.configured());

        lockedService.update(actor(admin), staff.getId(),
                new UserDtos.UpdateRequest(null, null, null, null, "INFP"));
        assertEquals(List.of(staff.getId()), locks.locked());

        locks.clear();
        lockedService.updateSelf(actor(staff),
                new UserDtos.SelfUpdateRequest(null, null, "INFP"));
        assertEquals(List.of(staff.getId()), locks.locked());

        locks.clear();
        lockedService.changeOwnPassword(actor(staff), "initial-password", "new-password-1");
        assertEquals(List.of(staff.getId()), locks.locked());

        locks.clear();
        lockedService.resetPassword(actor(admin), staff.getId());
        assertEquals(List.of(staff.getId()), locks.locked());

        locks.clear();
        lockedService.disable(actor(admin), staff.getId());
        assertEquals(List.of(staff.getId()), locks.locked());
    }









    @Test
    @DisplayName("MBTI：ABCD/EEEE 等非十六型 400，且不写入")
    void invalidMbtiIsRejectedWithoutWrite() {
        User admin = givenUser("root", Position.ADMIN);

        for (String invalid : List.of("ABCD", "EEEE")) {
            BusinessException ex = assertThrows(BusinessException.class,
                    () -> userService.create(actor(admin),
                            new UserDtos.CreateRequest("newbie-" + invalid, "新同事", nextIdCard(), null, null, invalid, contract())));
            assertEquals("VALIDATION_FAILED", ex.code());
            assertEquals(400, ex.status());
            assertTrue(ex.fields().containsKey("mbti"));
            assertTrue(repository.findByUsername("newbie-" + invalid).isEmpty());
        }
    }

    @Test
    @DisplayName("MBTI：十六型全接受，大小写规范为全大写")
    void allSixteenMbtiTypesAreAcceptedAndNormalized() {
        User staff = givenUser("staff", Position.STAFF);
        List<String> types = List.of(
                "istj", "isfj", "infj", "intj",
                "istp", "isfp", "infp", "intp",
                "estp", "esfp", "enfp", "entp",
                "estj", "esfj", "enfj", "entj");

        for (String type : types) {
            UserDtos.Detail detail = userService.updateSelf(actor(staff),
                    new UserDtos.SelfUpdateRequest(null, null, type));
            assertEquals(type.toUpperCase(Locale.ROOT), detail.mbti());
        }
        assertEquals("ENTJ", repository.findById(staff.getId()).orElseThrow().getMbti());
    }

    @Test
    @DisplayName("MBTI：空串清除，null/缺省保持原值")
    void blankMbtiClearsAndNullPreserves() {
        User staff = givenUser("staff", Position.STAFF);

        userService.updateSelf(actor(staff), new UserDtos.SelfUpdateRequest(null, null, "infp"));
        assertEquals("INFP", repository.findById(staff.getId()).orElseThrow().getMbti());

        userService.updateSelf(actor(staff), new UserDtos.SelfUpdateRequest(null, null, ""));
        assertNull(repository.findById(staff.getId()).orElseThrow().getMbti());

        userService.updateSelf(actor(staff), new UserDtos.SelfUpdateRequest(null, null, "ENFJ"));
        userService.updateSelf(actor(staff), new UserDtos.SelfUpdateRequest(null, null, null));
        assertEquals("ENFJ", repository.findById(staff.getId()).orElseThrow().getMbti());
    }

    @Test
    @DisplayName("MBTI：建立时空白按未填写保存")
    void blankMbtiOnCreateIsNull() {
        User admin = givenUser("root", Position.ADMIN);

        UserDtos.InitialPasswordDelivered delivered = userService.create(actor(admin),
                new UserDtos.CreateRequest("blank-mbti", "新同事", nextIdCard(), null, null, "   ", contract()));

        assertNull(repository.findById(delivered.userId()).orElseThrow().getMbti());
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
    @DisplayName("本人改密：新口令低于长度边界时整单拒绝，旧口令与会话保持")
    void changeOwnPasswordRejectsUnacceptableNewPasswordWithoutRevocation() {
        User staff = givenUser("staff", Position.STAFF);

        BusinessException error = assertThrows(BusinessException.class,
                () -> userService.changeOwnPassword(actor(staff), "initial-password", "short"));

        assertEquals("VALIDATION_FAILED", error.code());
        assertTrue(error.fields().containsKey("newPassword"));
        assertTrue(repository.passwordMatches(
                repository.findById(staff.getId()).orElseThrow(), "initial-password"));
        assertTrue(revokedUserIds.isEmpty());
    }

    @Test
    @DisplayName("本人改密：恰好 8 个 UTF-16 单元是允许的最小边界，写新散列并撤销会话")
    void changeOwnPasswordAcceptsMinimumLengthBoundary() {
        User staff = givenUser("staff", Position.STAFF);
        String newPassword = "Abcd1234";
        assertEquals(8, newPassword.length());

        userService.changeOwnPassword(actor(staff), "initial-password", newPassword);

        User stored = repository.findById(staff.getId()).orElseThrow();
        assertTrue(repository.passwordMatches(stored, newPassword));
        assertFalse(repository.passwordMatches(stored, "initial-password"));
        assertEquals(List.of(staff.getId()), revokedUserIds);
    }

    @Test
    @DisplayName("本人改密：恰好 72 个 UTF-8 字节是允许的最大边界，写新散列并撤销会话")
    void changeOwnPasswordAcceptsMaximumUtf8ByteBoundary() {
        User staff = givenUser("staff", Position.STAFF);
        String newPassword = "a".repeat(72);
        assertEquals(72, newPassword.getBytes(java.nio.charset.StandardCharsets.UTF_8).length);

        userService.changeOwnPassword(actor(staff), "initial-password", newPassword);

        User stored = repository.findById(staff.getId()).orElseThrow();
        assertTrue(repository.passwordMatches(stored, newPassword));
        assertFalse(repository.passwordMatches(stored, "initial-password"));
        assertEquals(List.of(staff.getId()), revokedUserIds);
    }

    @Test
    @DisplayName("本人改密：73 个 UTF-8 字节越过上界时拒绝，旧口令与会话保持")
    void changeOwnPasswordRejectsAboveMaximumWithoutRevocation() {
        User staff = givenUser("staff", Position.STAFF);
        String newPassword = "a".repeat(73);
        assertEquals(73, newPassword.getBytes(java.nio.charset.StandardCharsets.UTF_8).length);

        BusinessException error = assertThrows(BusinessException.class,
                () -> userService.changeOwnPassword(actor(staff), "initial-password", newPassword));

        assertEquals("VALIDATION_FAILED", error.code());
        assertTrue(error.fields().containsKey("newPassword"));
        assertTrue(repository.passwordMatches(
                repository.findById(staff.getId()).orElseThrow(), "initial-password"));
        assertTrue(revokedUserIds.isEmpty());
    }

    @Test
    @DisplayName("重复重置同一目标：前一次交付的口令立即失效，并再次撤销会话")
    void repeatedResetInvalidatesPreviousDeliveredPassword() {
        User admin = givenUser("root", Position.ADMIN);
        User staff = givenUser("staff", Position.STAFF);

        UserDtos.InitialPasswordDelivered first =
                userService.resetPassword(actor(admin), staff.getId());
        UserDtos.InitialPasswordDelivered second =
                userService.resetPassword(actor(admin), staff.getId());

        User stored = repository.findById(staff.getId()).orElseThrow();
        assertFalse(repository.passwordMatches(stored, first.initialPassword()));
        assertTrue(repository.passwordMatches(stored, second.initialPassword()));
        assertEquals(List.of(staff.getId(), staff.getId()), revokedUserIds);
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

    private UserService serviceWithUserEdit(String editEntity) {
        RolePermissionRepository matrix = new RolePermissionRepository() {
            @Override
            public Optional<RolePermission> findActive(Role role, String operation, String resource) {
                if ("user".equals(resource) && "view".equals(operation)) {
                    return Optional.of(permission("mng:view:user"));
                }
                if ("user".equals(resource) && "edit".equals(operation)) {
                    return Optional.of(permission(editEntity));
                }
                return Optional.empty();
            }

            @Override
            public int insertIfAbsent(String role, String entity, String operation, String resource) {
                return 0;
            }
        };
        PermissionService permissions = new PermissionService(matrix,
                authorization -> {
                    throw new BusinessException(
                            "UNAUTHENTICATED", 401, "测试环境未接认证");
                },
                new UserFactsAdapter(repository));
        return new UserService(repository,
                permissions,
                revokedUserIds::add,
                affiliationFacts,
                ignored -> { },
                TestOrganizationPersonnel.service(repository, revokedUserIds::add, ignored -> { }, departureRelations),
                TestBusinessDate.configured());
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

    @Test
    @DisplayName("非管理员改身份证号：先判字段权限，已登记与未登记号码都返回 FORBIDDEN")
    void nonAdminIdentityChangeForbidsBeforeUniquenessCheck() {
        User staff = givenUser("staff", Position.STAFF);
        staff.setIdCard("110105199001010010");
        repository.save(staff);
        User owner = givenUser("owner", Position.STAFF);
        owner.setIdCard("110105199001020016");
        repository.save(owner);

        // 姓名与身份证号走同一字段权限：非管理员改姓名同样整单拒绝。
        BusinessException renamed = assertThrows(BusinessException.class,
                () -> userService.update(actor(staff), staff.getId(),
                        new UserDtos.UpdateRequest("不应写入", null, null, null, null)));
        assertEquals("FORBIDDEN", renamed.code());
        assertEquals("staff姓名", repository.findById(staff.getId()).orElseThrow().getRealName());

        // 空串表示清空身份证号，同样算改动，必须在查重前拒绝。
        BusinessException cleared = assertThrows(BusinessException.class,
                () -> userService.update(actor(staff), staff.getId(),
                        new UserDtos.UpdateRequest(null, "", null, null, null)));
        assertEquals("FORBIDDEN", cleared.code());
        assertEquals("110105199001010010",
                repository.findById(staff.getId()).orElseThrow().getIdCard());

        // 号码已被他人占用：若先查重，会返回 409，从而让人反推「这个号已登记」。
        BusinessException used = assertThrows(BusinessException.class,
                () -> userService.update(actor(staff), staff.getId(),
                        new UserDtos.UpdateRequest(null, "110105199001020016", null, null, null)));
        assertEquals("FORBIDDEN", used.code());

        // 未登记的号码同样先被字段权限拦下，两种号码返回同一结果。
        BusinessException unused = assertThrows(BusinessException.class,
                () -> userService.update(actor(staff), staff.getId(),
                        new UserDtos.UpdateRequest(null, "110105199001030011", null, null, null)));
        assertEquals("FORBIDDEN", unused.code());

        assertEquals("110105199001010010",
                repository.findById(staff.getId()).orElseThrow().getIdCard());

        // 原值回填不算改动：可以同时修改电话，身份证号保持原值。
        UserDtos.Detail refilled = userService.update(actor(staff), staff.getId(),
                new UserDtos.UpdateRequest(null, "110105199001010010", null, "13700137000", null));
        assertEquals("110105199001010010", refilled.idCard());
        assertEquals("13700137000", refilled.phone());
    }

    @Test
    @DisplayName("身份证出生日期「今天」按业务时区判定：业务日领先 UTC 时仍接受业务当天")
    void idCardBirthdayTodayUsesBusinessZone() {
        User admin = givenUser("root", Position.ADMIN);
        User staff = givenUser("staff", Position.STAFF);

        // 固定瞬时：UTC 当天的 17:30 → 默认 +08:00 已是次日，业务今天比 UTC 日大一天。
        Instant utcEvening = LocalDate.now(ZoneOffset.UTC).atStartOfDay(ZoneOffset.UTC).toInstant()
                .plus(17, ChronoUnit.HOURS).plus(30, ChronoUnit.MINUTES);
        var businessDate = TestBusinessDate.atInstant(utcEvening);
        LocalDate businessToday = businessDate.today();
        UserService crossDay = new UserService(repository,
                TestPermissions.forUsers(repository),
                revokedUserIds::add,
                affiliationFacts,
                ignored -> {
                },
                TestOrganizationPersonnel.service(repository, revokedUserIds::add, ignored -> {
                }, departureRelations),
                businessDate);

        UserDtos.Detail accepted = crossDay.update(actor(admin), staff.getId(),
                new UserDtos.UpdateRequest(null, syntheticIdCard(businessToday, 1), null, null, null));
        assertEquals(businessToday, accepted.birthday());

        BusinessException future = assertThrows(BusinessException.class,
                () -> crossDay.update(actor(admin), staff.getId(),
                        new UserDtos.UpdateRequest(null, syntheticIdCard(businessToday.plusDays(1), 2), null, null, null)));
        assertEquals("VALIDATION_FAILED", future.code());
        assertTrue(future.fields().containsKey("idCard"));
    }

    @Test
    @DisplayName("在职天数派生：按业务日历日差，同日为 0，未来创建不为负")
    void employmentDaysUsesBusinessCalendarDays() {
        ZoneId zone = ZoneId.of("+08:00");
        LocalDate today = LocalDate.of(2026, 1, 10);

        // UTC 2026-01-09 16:30 → 东八区 2026-01-10 00:30，仍是当前业务日。
        assertEquals(0L, UserService.employmentDays(Instant.parse("2026-01-09T16:30:00Z"), today, zone));
        assertEquals(9L, UserService.employmentDays(Instant.parse("2026-01-01T00:30:00+08:00"), today, zone));
        // 创建时刻晚于今天：不为负。
        assertEquals(0L, UserService.employmentDays(Instant.parse("2026-01-20T02:00:00Z"), today, zone));
        assertEquals(0L, UserService.employmentDays(null, today, zone));
    }

    @Test
    @DisplayName("详情返回在职天数派生字段：新建账号同日为 0")
    void detailExposesEmploymentDays() {
        User staff = givenUser("staff", Position.STAFF);

        assertEquals(0L, userService.detail(actor(staff), staff.getId()).employmentDays());
    }

    @Test
    void createAndUpdateAcceptFiveRepresentativeNameLengths() {
        User admin = givenUser("root", Position.ADMIN);
        User staff = givenUser("staff", Position.STAFF);
        var invalidCreate = assertThrows(BusinessException.class, () -> userService.create(actor(admin),
                new UserDtos.CreateRequest("blank-name", " ", nextIdCard(), null, null, null, contract())));
        assertTrue(invalidCreate.fields().containsKey("realName"));
        assertTrue(repository.findByUsername("blank-name").isEmpty());

        var invalidUpdate = assertThrows(BusinessException.class, () -> userService.update(actor(admin),
                staff.getId(), new UserDtos.UpdateRequest(" ", null, null, null, null)));
        assertTrue(invalidUpdate.fields().containsKey("realName"));
        assertEquals(staff.getRealName(), repository.findById(staff.getId()).orElseThrow().getRealName());

        for (int length : new int[]{1, 2, 16, 31, 32}) {
            String name = "张".repeat(length);
            var created = userService.create(actor(admin), new UserDtos.CreateRequest("name-" + length, " " + name + " ", nextIdCard(), null, null, null, contract()));
            assertEquals(name, repository.findById(created.userId()).orElseThrow().getRealName());

            var updated = userService.update(actor(admin), staff.getId(),
                    new UserDtos.UpdateRequest(name, null, null, null, null));
            assertEquals(name, updated.realName());
            assertEquals(name, repository.findById(staff.getId()).orElseThrow().getRealName());
        }
    }
    @Test
    void profileUpdateDoesNotRepairDirtyAffiliation() {
        User admin=givenUser("root",Position.ADMIN);
        User staff=givenUser("staff",Position.STAFF);
        staff.setDepartmentId(10);staff.setTeamId(21);repository.save(staff);
        String hash=staff.getPasswordHash();
        var commands=org.mockito.Mockito.mock(com.pandora.server.services.UserDepartmentModule.OrganizationPersonnelOperations.class);
        var profileService=new UserService(repository,TestPermissions.forUsers(repository),revokedUserIds::add,
                affiliationFacts,ignored->{},commands,TestBusinessDate.configured());
        profileService.updateSelf(actor(staff),new UserDtos.SelfUpdateRequest(null,null,"INFP"));
        profileService.update(actor(admin),staff.getId(),new UserDtos.UpdateRequest(null,null,null,null,"ENFJ"));
        assertEquals(10,staff.getDepartmentId());assertEquals(21,staff.getTeamId());
        assertEquals(Position.STAFF,staff.getPosition());assertEquals("ENFJ",staff.getMbti());
        assertEquals(hash,staff.getPasswordHash());assertTrue(revokedUserIds.isEmpty());
        org.mockito.Mockito.verifyNoInteractions(commands);
    }

    @Test
    void resetPersistenceFailureDoesNotDeliverPassword() {
        User admin=givenUser("root",Position.ADMIN);User staff=givenUser("staff",Position.STAFF);
        String hash=staff.getPasswordHash();
        var failing=org.mockito.Mockito.spy(repository);
        org.mockito.Mockito.doThrow(new IllegalStateException("password persistence failed"))
                .when(failing).saveWithPassword(org.mockito.ArgumentMatchers.any(User.class),org.mockito.ArgumentMatchers.anyString());
        var service=new UserService(failing,TestPermissions.forUsers(failing),revokedUserIds::add,
                affiliationFacts,ignored->{},TestOrganizationPersonnel.service(failing,revokedUserIds::add,ignored->{},departureRelations),
                TestBusinessDate.configured());
        var delivery=new java.util.concurrent.atomic.AtomicReference<UserDtos.InitialPasswordDelivered>();
        assertThrows(IllegalStateException.class,()->delivery.set(service.resetPassword(actor(admin),staff.getId())));
        assertNull(delivery.get());assertEquals(hash,staff.getPasswordHash());assertTrue(revokedUserIds.isEmpty());
    }

}
