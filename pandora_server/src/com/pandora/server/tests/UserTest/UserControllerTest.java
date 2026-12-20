package com.pandora.server.tests.UserTest;





import com.pandora.server.tests.shared.TestBusinessDate;
import com.pandora.server.tests.UserDepartmentTest.TestOrganizationPersonnel;
import com.pandora.server.tests.RolePermissionTest.MatrixRolePermissions;
import com.pandora.server.tests.UserDepartmentTest.FakeUserAffiliationFacts;
import com.pandora.server.services.UserModule.UserFactsAdapter;
import com.pandora.server.controller.GlobalExceptionHandler;
import com.pandora.server.controller.ProfileController;
import com.pandora.server.controller.UserController;
import com.pandora.server.controller.OrganizationPersonnelController;
import com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder;
import com.pandora.server.controller.UserRequestJsonStrictness;
import com.pandora.server.services.UserModule.CurrentActorPort;
import com.pandora.server.requests.DepartmentSummary;
import com.pandora.server.requests.TeamSummary;
import com.pandora.server.schema.AccountStatus;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.User;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.shared.BusinessException;

import java.time.LocalDate;
import com.pandora.server.services.UserService;
import com.pandora.server.services.UserModule.UserOperations;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.http.MediaType;
import org.springframework.http.converter.json.JacksonJsonHttpMessageConverter;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;
import tools.jackson.databind.json.JsonMapper;

import java.util.List;
import java.util.Locale;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/**
 * 用户 HTTP 合同：MBTI 在后端拦截非法值、详情返回组织归属、职位变更受组织上限约束。
 *
 * <p>控制器、异常处理与服务层都是生产实现；只把用户存储、权限矩阵和组织归属事实
 * 换成内存替身。它验证的是「绕过前端直接发 HTTP」也走同一条校验链。
 */
public class UserControllerTest {

    private final InMemoryUserRepository users = new InMemoryUserRepository();
    private final FakeUserAffiliationFacts affiliationFacts = new FakeUserAffiliationFacts();

    private User admin;
    private User target;
    private MockMvc mvc;

    @BeforeEach
    void setUp() {
        admin = users.saveWithPassword(new User("root", "管理员", Position.ADMIN), "initial-password");
        target = users.saveWithPassword(new User("target", "目标", Position.STAFF), "initial-password");
        CurrentActorPort actors = authorization -> admin.getId();
        PermissionService permissions = new PermissionService(
                new MatrixRolePermissions(), actors, new UserFactsAdapter(users));
        var operations = new UserOperations(users,
                permissions,
                ignored -> {
        },
                affiliationFacts,
                ignored -> {
        },
                TestOrganizationPersonnel.service(users, ignored -> {
        }, ignored -> {
        }, new FakeUserDepartureRelations()),
                TestBusinessDate.configured());
        operations.setTableQuery(users.tableQuery());
        UserService userService = new UserService(operations, (who, request, invalidator) -> {
            if (request.contract() == null) {
                throw BusinessException.invalid("contract", "首份劳动合同不能为空");
            }
            invalidator.run();
            return operations.create(who, request);
        });
        JsonMapper.Builder mapper = JsonMapper.builder().findAndAddModules();
        UserRequestJsonStrictness.configure(mapper);
        mvc = MockMvcBuilders.standaloneSetup(new UserController(permissions, userService),
                        new ProfileController(permissions, userService),
                        new OrganizationPersonnelController(
                                TestOrganizationPersonnel.restoreService(users, AdminAuditRecorder.NOOP),
                                permissions, null, null))
                .setMessageConverters(new JacksonJsonHttpMessageConverter(mapper))
                .setControllerAdvice(new GlobalExceptionHandler())
                .build();
    }

    @Test
    void updateAndRestorePathsDoNotRequireContract() throws Exception {
        String path = "/api/users/" + target.getId();
        mvc.perform(put(path).contentType(MediaType.APPLICATION_JSON)
                        .content("{\"realName\":\"更新姓名\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.realName").value("更新姓名"));
        mvc.perform(post(path + "/disable")).andExpect(status().isOk());
        assertFalse(target.isActive());
        mvc.perform(post(path + "/restore"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.success").value(true));
        assertTrue(target.isActive());
        assertEquals("更新姓名", target.getRealName());
    }

    private static String contractJson() {
        return "\"contract\":{\"contractNo\":\"HT-1\",\"termType\":\"FIXED\","
                + "\"signedOn\":\"2026-01-01\",\"startsOn\":\"2026-01-01\","
                + "\"endsOn\":\"2026-12-31\",\"salary\":\"8000\","
                + "\"uploadReceipt\":\"receipt-1\"}";
    }

    private String userJson(String username, String realName, String position, String mbti) {
        return "{\"username\":\"" + username + "\",\"realName\":\"" + realName
                + "\",\"idCard\":\"" + TestIdCards.next()
                + "\",\"phone\":null,\"mbti\":\"" + mbti + "\","
                + contractJson() + "}";
    }

    @Test
    void invalidTableParametersAreRejectedBeforeQuery() throws Exception {
        mvc.perform(get("/api/users").param("sortBy", "passwordHash"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.fields.sortBy").exists());
        mvc.perform(get("/api/users").param("status", "ALL").param("statuses", "ENABLED"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.fields.statuses").exists());
        mvc.perform(get("/api/users").param("realName", "字".repeat(33)))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.fields.realName").exists());
    }

    @Test
    @DisplayName("用户表格超大页码返回结构化 400 且用户数据不变")
    void oversizedPageRejected() throws Exception {
        long countBefore = users.count();
        String usernameBefore = target.getUsername();
        String realNameBefore = target.getRealName();
        var result = mvc.perform(get("/api/users")
                        .param("page", "2147483647").param("size", "20"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.success").value(false))
                .andExpect(jsonPath("$.data").isEmpty())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.page").exists())
                .andReturn();
        String body = result.getResponse().getContentAsString();
        assertFalse(body.contains("Exception"));
        assertFalse(body.contains("stacktrace"));
        assertFalse(body.contains("SQL"));
        assertEquals(countBefore, users.count());
        assertEquals(usernameBefore, target.getUsername());
        assertEquals(realNameBefore, target.getRealName());
    }

    @Test
    @DisplayName("重复在岗或离职身份证均返回原人员标识，冲突不创建或复职账户")
    void duplicateIdentityReturnsOriginalUserIdWithoutCreatingAccount() throws Exception {
        String card = TestIdCards.next();
        target.setIdCard(card);
        users.save(target);
        String passwordHash = target.getPasswordHash();
        long count = users.count();
        String body = "{\"username\":\"another\",\"realName\":\"新同事\",\"idCard\":\"" + card + "\","
                + contractJson() + "}";
        mvc.perform(post("/api/users").contentType(MediaType.APPLICATION_JSON).content(body))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.error.fields.existingUserId").value(Long.toString(target.getId())))
                .andExpect(jsonPath("$.error.fields.idCard").value("已有此人（仍然在岗）"));
        target.setStatus(AccountStatus.DISABLED);
        target.setDepartmentId(10);
        target.setTeamId(11);
        target.setPosition(Position.TEAM_LEAD);
        users.save(target);
        mvc.perform(post("/api/users").contentType(MediaType.APPLICATION_JSON).content(body))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.error.fields.existingUserId").value(Long.toString(target.getId())))
                .andExpect(jsonPath("$.error.fields.idCard").value("请为其办理复职（已离职）"));
        assertEquals(AccountStatus.DISABLED, target.getStatus());
        assertEquals(count, users.count());
        assertTrue(users.findByUsername("another").isEmpty());
        assertEquals(Position.TEAM_LEAD, target.getPosition());
        assertEquals(10, target.getDepartmentId());
        assertEquals(11, target.getTeamId());
        assertEquals(passwordHash, target.getPasswordHash());
    }

    @Test
    @DisplayName("HTTP 绕过前端：ABCD 建立返回 400 且不写入")
    void invalidMbtiOnCreateIsRejectedOverHttp() throws Exception {
        mvc.perform(post("/api/users")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(userJson("newbie", "新同事", "员工", "ABCD")))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.success").value(false))
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.mbti").exists());

        assertTrue(users.findByUsername("newbie").isEmpty());
    }

    @Test
    @DisplayName("HTTP 用户请求携带形状外字段：整单 400 且不写入")
    void unknownFieldsOnUserRequestsAreRejectedOverHttp() throws Exception {
        mvc.perform(put("/api/users/" + target.getId())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"realName\":\"不应写入\",\"age\":28,\"email\":\"changed@example.com\"}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"));

        assertEquals("目标", users.findById(target.getId()).orElseThrow().getRealName());
        assertNull(users.findById(target.getId()).orElseThrow().getEmail());

        mvc.perform(post("/api/users")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"username\":\"unknown-field\",\"realName\":\"新人\","
                                + "\"position\":\"员工\",\"id_card\":\"x\"}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"));

        assertTrue(users.findByUsername("unknown-field").isEmpty());
    }

    @Test
    void selfUpdateWithIdentityFieldsRejectsEntireRequest() throws Exception {
        admin.setBirthday(LocalDate.of(1980, 1, 1));
        users.save(admin);
        String beforeName = admin.getRealName();
        String beforeIdCard = admin.getIdCard();
        String beforeEmail = admin.getEmail();
        LocalDate beforeBirthday = admin.getBirthday();
        Position beforePosition = admin.getPosition();
        mvc.perform(put("/api/profile")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"realName\":\"不应写入\",\"idCard\":\"110101199001011234\","
                                + "\"birthday\":\"2000-01-01\",\"email\":\"changed@example.com\"}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"));
        User stored = users.findById(admin.getId()).orElseThrow();
        assertEquals(beforeName, stored.getRealName());
        assertEquals(beforeIdCard, stored.getIdCard());
        assertEquals(beforeEmail, stored.getEmail());
        assertEquals(beforeBirthday, stored.getBirthday());
        assertEquals(beforePosition, stored.getPosition());
    }

    @Test
    @DisplayName("独立生日字段：合法日期、非法日期、空串与 null 都整单 400，不改变用户")
    void independentBirthdayIsRejectedWithoutChangingUser() throws Exception {
        target.setBirthday(LocalDate.of(1990, 1, 2));
        List<String> bodies = List.of(
                "{\"birthday\":\"2026-02-30\",\"realName\":\"不应写入\"}",
                "{\"birthday\":\"2000-01-01\",\"realName\":\"不应写入\"}",
                "{\"birthday\":\"\"}",
                "{\"birthday\":\"   \"}",
                "{\"birthday\":null}");
        for (String body : bodies) {
            mvc.perform(put("/api/users/" + target.getId())
                            .contentType(MediaType.APPLICATION_JSON)
                            .content(body))
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"));
            User stored = users.findById(target.getId()).orElseThrow();
            assertEquals(LocalDate.of(1990, 1, 2), stored.getBirthday());
            assertEquals("目标", stored.getRealName());
        }
    }

    @Test
    void misspelledBirthdayFieldIsRejectedWithoutChangingUser() throws Exception {
        target.setBirthday(LocalDate.of(1990, 1, 2));
        mvc.perform(put("/api/users/" + target.getId())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"birthDay\":\"2000-01-01\",\"realName\":\"不应写入\"}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"));
        User stored = users.findById(target.getId()).orElseThrow();
        assertEquals(LocalDate.of(1990, 1, 2), stored.getBirthday());
        assertEquals("目标", stored.getRealName());
    }

    @Test
    @DisplayName("HTTP 绕过前端：EEEE 更新返回 400 且目标资料不变")
    void invalidMbtiOnUpdateIsRejectedWithoutWriteOverHttp() throws Exception {
        mvc.perform(put("/api/users/" + target.getId())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"realName\":\"不应写入\",\"mbti\":\"EEEE\"}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.mbti").exists());

        User stored = users.findById(target.getId()).orElseThrow();
        assertEquals("目标", stored.getRealName());
        assertNull(stored.getMbti());
    }

    @Test
    @DisplayName("HTTP：十六型逐一大写规范化，空串清空但缺省保持原值")
    void allSixteenMbtiTypesAreAcceptedOverHttpAndBlankClears() throws Exception {
        List<String> types = List.of(
                "istj", "isfj", "infj", "intj",
                "istp", "isfp", "infp", "intp",
                "estp", "esfp", "enfp", "entp",
                "estj", "esfj", "enfj", "entj");

        for (String type : types) {
            mvc.perform(put("/api/users/" + target.getId())
                            .contentType(MediaType.APPLICATION_JSON)
                            .content("{\"mbti\":\"" + type + "\"}"))
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.data.mbti").value(type.toUpperCase(Locale.ROOT)));
        }

        mvc.perform(put("/api/users/" + target.getId())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"mbti\":\"\"}"))
                .andExpect(status().isOk());
        assertNull(users.findById(target.getId()).orElseThrow().getMbti());

        mvc.perform(put("/api/users/" + target.getId())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"mbti\":\"ENFJ\"}"))
                .andExpect(status().isOk());
        mvc.perform(put("/api/users/" + target.getId())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"realName\":\"目标\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.mbti").value("ENFJ"));
    }

    @Test
    @DisplayName("HTTP 列表：keyword 在姓名/登录名/电话间 OR，total 为最终集合")
    void listKeywordSearchOverHttp() throws Exception {
        users.saveWithPassword(new User("login-name", "Alice Name", Position.STAFF), "initial-password");
        users.saveWithPassword(new User("alice.login", "登录员", Position.STAFF), "initial-password");
        User byPhone = users.saveWithPassword(new User("phone-user", "电话员", Position.STAFF), "initial-password");
        byPhone.setPhone("+86 138-ALICE");
        users.save(byPhone);

        mvc.perform(get("/api/users")
                        .param("keyword", "  ALICE  ")
                        .param("size", "20"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.total").value(3))
                .andExpect(jsonPath("$.data.items.length()").value(3))
                .andExpect(jsonPath("$.data.last").value(true));
    }

    @Test
    @DisplayName("HTTP 列表：status=ALL 一次结果包含在岗与离职")
    void listAllStatusOverHttp() throws Exception {
        users.saveWithPassword(new User("alice-on", "Alice On", Position.STAFF), "initial-password");
        User off = users.saveWithPassword(new User("alice-off", "Alice Off", Position.STAFF), "initial-password");
        off.setStatus(AccountStatus.DISABLED);
        users.save(off);

        mvc.perform(get("/api/users")
                        .param("status", "ALL")
                        .param("keyword", "alice")
                        .param("size", "20"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.total").value(2))
                .andExpect(jsonPath("$.data.items.length()").value(2))
                .andExpect(jsonPath("$.data.items[0].departments").doesNotExist())
                .andExpect(jsonPath("$.data.items[0].teams").doesNotExist());
    }

    @Test
    @DisplayName("HTTP 资料更新：电话/MBTI空串清空，生日省略保留")
    void blankTextClearsOverHttp() throws Exception {
        target.setBirthday(LocalDate.of(1990, 1, 1));
        target.setPhone("010-1234");
        target.setMbti("INFP");
        users.save(target);

        mvc.perform(put("/api/users/" + target.getId())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"phone\":\"\",\"mbti\":\"\"}"))
                .andExpect(status().isOk());

        User stored = users.findById(target.getId()).orElseThrow();
        assertNull(stored.getPhone());
        assertNull(stored.getMbti());
        assertEquals(LocalDate.of(1990, 1, 1), stored.getBirthday());
    }

    @Test
    @DisplayName("HTTP 详情：返回有效部门/团队归属与团队所属部门标识")
    void detailReturnsAffiliationProjectionOverHttp() throws Exception {
        affiliationFacts
                .withDepartments(new DepartmentSummary(10, "研发部", 7L))
                .withTeams(new TeamSummary(100, "平台组", 10, 7L));

        mvc.perform(get("/api/users/" + target.getId()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.department.deptId").value(10))
                .andExpect(jsonPath("$.data.department.deptName").value("研发部"))
                .andExpect(jsonPath("$.data.team.teamId").value(100))
                .andExpect(jsonPath("$.data.team.teamName").value("平台组"))
                .andExpect(jsonPath("$.data.team.deptId").value(10));
    }

    @Test
    @DisplayName("HTTP 详情：返回姓名/身份证/邮箱/生日/职位/电话/MBTI/在岗状态且不含年龄")
    void detailExposesProfileFieldsWithoutAge() throws Exception {
        target.setIdCard("11010519491231002X");
        target.setEmail("target@example.com");
        target.setBirthday(LocalDate.of(1990, 1, 2));
        target.setPhone("010-1234");
        target.setMbti("INFP");
        users.save(target);

        mvc.perform(get("/api/users/" + target.getId()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.realName").value("目标"))
                .andExpect(jsonPath("$.data.idCard").value("11010519491231002X"))
                .andExpect(jsonPath("$.data.email").value("target@example.com"))
                .andExpect(jsonPath("$.data.birthday").value("1990-01-02"))
                .andExpect(jsonPath("$.data.position").value("员工"))
                .andExpect(jsonPath("$.data.phone").value("010-1234"))
                .andExpect(jsonPath("$.data.mbti").value("INFP"))
                .andExpect(jsonPath("$.data.status").value("ENABLED"))
                .andExpect(jsonPath("$.data.age").doesNotExist());
    }

    @Test
    @DisplayName("HTTP 详情：未登记身份证号/邮箱/生日时字段为空，不是空串或占位值")
    void detailWithoutIdentityFieldsKeepsThemNull() throws Exception {
        User unregistered = users.saveWithPassword(
                new User("unregistered", "未登记", Position.STAFF), "initial-password");

        mvc.perform(get("/api/users/" + unregistered.getId()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.idCard").doesNotExist())
                .andExpect(jsonPath("$.data.email").doesNotExist())
                .andExpect(jsonPath("$.data.birthday").doesNotExist());
    }

    @Test
    @DisplayName("HTTP 用户详情/列表只暴露受控 avatarUrl，不泄露存储路径")
    void avatarUrlIsExposedWithoutStoragePath() throws Exception {
        String version = "00000000-0000-0000-0000-000000000001";

        // 从未上传头像时，详情与摘要都不返回 avatarUrl。
        mvc.perform(get("/api/users/" + target.getId()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.avatarUrl").doesNotExist());
        mvc.perform(get("/api/users").param("keyword", "target"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.items[0].avatarUrl").doesNotExist());

        target.setAvatarObjectKey("avatars/" + target.getId() + "/" + version + ".png");
        users.save(target);

        mvc.perform(get("/api/users/" + target.getId()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.avatarUrl").value(
                        "/api/users/" + target.getId() + "/avatar?v=" + version))
                .andExpect(jsonPath("$.data.avatarUrl").value(
                        org.hamcrest.Matchers.not(
                                org.hamcrest.Matchers.containsString("avatars/"))));

        mvc.perform(get("/api/users").param("keyword", "target"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.items[0].avatarUrl").value(
                        "/api/users/" + target.getId() + "/avatar?v=" + version));

        target.setAvatarObjectKey("../outside.png");
        users.save(target);
        mvc.perform(get("/api/users/" + target.getId()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.avatarUrl").doesNotExist());
    }

    @Test
    @DisplayName("HTTP 职位变更：组织上限不满足返回 400 position，且资料与关系不变")
    void positionChangeRejectedOverHttp() throws Exception {
        affiliationFacts
                .withTeams(new TeamSummary(100, "平台组", 10, 7L))
                .withPositionFits(false);

        mvc.perform(put("/api/users/" + target.getId())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"realName\":\"不应写入\",\"position\":\"部门老总\",\"mbti\":\"ENFJ\"}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.success").value(false));

        User stored = users.findById(target.getId()).orElseThrow();
        assertEquals(Position.STAFF, stored.getPosition());
        assertEquals("目标", stored.getRealName());
        assertNull(stored.getMbti());
    }
}
