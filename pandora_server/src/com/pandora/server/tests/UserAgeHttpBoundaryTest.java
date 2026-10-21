package com.pandora.server.tests;

import com.pandora.server.adapters.UserFactsAdapter;
import com.pandora.server.controller.GlobalExceptionHandler;
import com.pandora.server.controller.ProfileController;
import com.pandora.server.controller.UserController;
import com.pandora.server.ports.CurrentActorPort;
import com.pandora.server.ports.UserAffiliationFacts;
import com.pandora.server.ports.UserDepartureRelationsPort;
import com.pandora.server.ports.UserLifecycleLockPort;
import com.pandora.server.requests.UserDtos;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.User;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.RelationReadGate;
import com.pandora.server.services.UserService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/**
 * 三个用户请求 DTO 的年龄 JSON 严格边界 HTTP 回归。
 *
 * <p>用实际控制器 + 全局异常处理 + 当前 6 参 UserService + 内存仓储，
 * 验证小数/科学计数法不会经 Jackson 被截断成整数，且稳定返回 400
 * VALIDATION_FAILED；null/缺省保留、0/150 合法、业务范围与名称/电话/初始密码
 * 不回归。测试只新增，不修改既有 controller 测试。
 */
class UserAgeHttpBoundaryTest {

    private final InMemoryUserRepository users = new InMemoryUserRepository();

    private User admin;
    private User staff;
    private MockMvc mvc;

    @BeforeEach
    void setUp() {
        admin = users.saveWithPassword(new User("root", "管理员", Position.ADMIN), "initial-password");
        staff = users.saveWithPassword(new User("target", "目标", Position.STAFF), "initial-password");
        staff.setAge(30);
        staff.setPhone("010-1234");
        users.save(staff);

        CurrentActorPort actors = authorization ->
                "staff".equals(authorization) ? staff.getId() : admin.getId();
        PermissionService permissions = new PermissionService(
                new MatrixRolePermissions(), actors, new UserFactsAdapter(users));
        UserAffiliationFacts affiliations = new UserAffiliationFacts() {
            @Override
            public Affiliations find(long userId) {
                return Affiliations.empty();
            }

            @Override
            public boolean fitsPosition(long userId, Position position) {
                return true;
            }
        };
        UserService service = new UserService(users, permissions, ignored -> {
        }, affiliations, ignored -> {
        }, new FakeUserDepartureRelations());
        RelationReadGate readGate = org.mockito.Mockito.mock(RelationReadGate.class);
        mvc = MockMvcBuilders.standaloneSetup(
                        new UserController(permissions, service, readGate),
                        new ProfileController(permissions, service, readGate))
                .setControllerAdvice(new GlobalExceptionHandler())
                .build();
    }

    private ResultActions create(String json) throws Exception {
        return mvc.perform(post("/api/users")
                .header("Authorization", "admin")
                .contentType(MediaType.APPLICATION_JSON)
                .content(json));
    }

    private ResultActions adminUpdate(String json) throws Exception {
        return mvc.perform(put("/api/users/" + staff.getId())
                .header("Authorization", "admin")
                .contentType(MediaType.APPLICATION_JSON)
                .content(json));
    }

    private ResultActions selfUpdate(String json) throws Exception {
        return mvc.perform(put("/api/profile")
                .header("Authorization", "staff")
                .contentType(MediaType.APPLICATION_JSON)
                .content(json));
    }

    private User storedStaff() {
        return users.findById(staff.getId()).orElseThrow();
    }

    @Test
    @DisplayName("创建：1.5/1e-2/精度小数/布尔/文本拒绝，400 且不建用户")
    void createRejectsNonIntegerValues() throws Exception {
        for (String invalid : new String[]{"1.5", "1e-2", "1.0000000000000001", "true", "\"abc\""}) {
            create("{\"username\":\"bad-" + invalid.replace("\"", "")
                    + "\",\"realName\":\"新同事\",\"age\":" + invalid
                    + ",\"position\":\"员工\"}")
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.success").value(false))
                    .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"));
            assertFalse(users.findByUsername("bad-" + invalid.replace("\"", "")).isPresent());
        }
    }

    @Test
    @DisplayName("创建：null/缺省保留为空，0/150 合法，姓名电话与初始密码不回归")
    void createKeepsNullAbsentAndValidRange() throws Exception {
        create("{\"username\":\"absent-age\",\"realName\":\"无龄\",\"position\":\"员工\"}")
                .andExpect(status().isOk());
        assertNull(users.findByUsername("absent-age").orElseThrow().getAge());

        create("{\"username\":\"null-age\",\"realName\":\"空龄\",\"age\":null,\"position\":\"员工\"}")
                .andExpect(status().isOk());
        assertNull(users.findByUsername("null-age").orElseThrow().getAge());

        create("{\"username\":\"empty-age\",\"realName\":\"空串龄\",\"age\":\"\",\"position\":\"员工\"}")
                .andExpect(status().isOk());
        assertNull(users.findByUsername("empty-age").orElseThrow().getAge());

        create("{\"username\":\"decimal-one\",\"realName\":\"小数一\",\"age\":1.0,\"position\":\"员工\"}")
                .andExpect(status().isOk());
        assertEquals(1, users.findByUsername("decimal-one").orElseThrow().getAge());
        create("{\"username\":\"scientific-100\",\"realName\":\"科学百\",\"age\":1e2,\"position\":\"员工\"}")
                .andExpect(status().isOk());
        assertEquals(100, users.findByUsername("scientific-100").orElseThrow().getAge());

        String body = create("{\"username\":\"normal\",\"realName\":\"正常\",\"age\":150,"
                + "\"position\":\"员工\",\"phone\":\"010-1234\",\"mbti\":\"infp\"}")
                .andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString();
        User created = users.findByUsername("normal").orElseThrow();
        assertEquals(150, created.getAge());
        assertEquals("010-1234", created.getPhone());
        assertEquals("INFP", created.getMbti());
        // 初始密码仍由系统生成并只在本次响应交付。
        assertTrue(body.contains("\"initialPassword\""));
        assertNotNull(body);
    }

    @Test
    @DisplayName("管理员更新：1.5 直接 400，姓名/电话/年龄不半写")
    void adminUpdateRejectsFractionalWithoutPartialWrite() throws Exception {
        adminUpdate("{\"realName\":\"不应写入\",\"age\":1.5,\"phone\":\"999\"}")
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.success").value(false))
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"));

        User stored = storedStaff();
        assertEquals("目标", stored.getRealName());
        assertEquals("010-1234", stored.getPhone());
        assertEquals(30, stored.getAge());
    }

    @Test
    @DisplayName("本人更新：1.5 直接 400，资料不半写")
    void selfUpdateRejectsFractionalWithoutPartialWrite() throws Exception {
        selfUpdate("{\"realName\":\"不应写入\",\"age\":1.5,\"phone\":\"999\"}")
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"));

        User stored = storedStaff();
        assertEquals("目标", stored.getRealName());
        assertEquals("010-1234", stored.getPhone());
        assertEquals(30, stored.getAge());
    }

    @Test
    @DisplayName("更新：null/缺省保留原年龄，0/150 合法，-1/151 业务拒绝")
    void updateKeepsNullOrAbsentAndEnforcesRange() throws Exception {
        adminUpdate("{\"realName\":\"改名\"}").andExpect(status().isOk());
        assertEquals(30, storedStaff().getAge());

        adminUpdate("{\"age\":null,\"phone\":\"020\"}").andExpect(status().isOk());
        assertEquals(30, storedStaff().getAge());
        assertEquals("020", storedStaff().getPhone());

        adminUpdate("{\"age\":\"\"}").andExpect(status().isOk());
        assertEquals(30, storedStaff().getAge());

        adminUpdate("{\"age\":0}").andExpect(status().isOk());
        assertEquals(0, storedStaff().getAge());
        adminUpdate("{\"age\":150}").andExpect(status().isOk());
        assertEquals(150, storedStaff().getAge());

        adminUpdate("{\"age\":-1}").andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.fields.age").exists());
        adminUpdate("{\"age\":151}").andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.fields.age").exists());
        adminUpdate("{\"age\":151.0}").andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.fields.age").exists());
        adminUpdate("{\"age\":1e3}").andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.fields.age").exists());
        assertEquals(150, storedStaff().getAge());
    }

    @Test
    @DisplayName("数字字符串整数仍兼容；非整数文本拒绝")
    void numericIntegerStringRemainsCompatible() throws Exception {
        adminUpdate("{\"age\":\"30\"}").andExpect(status().isOk());
        assertEquals(30, storedStaff().getAge());

        adminUpdate("{\"age\":\"1.0\"}").andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"));
        assertEquals(30, storedStaff().getAge());
    }

    @Test
    @DisplayName("本人更新：null/缺省保留，非整数科学计数拒绝，1e2 合法")
    void selfUpdateKeepsNormalEditsAndRejectsNonInteger() throws Exception {
        selfUpdate("{\"phone\":\"022\"}").andExpect(status().isOk());
        assertEquals(30, storedStaff().getAge());
        selfUpdate("{\"age\":null}").andExpect(status().isOk());
        assertEquals(30, storedStaff().getAge());

        selfUpdate("{\"realName\":\"不应写入\",\"age\":1e-2}").andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"));
        assertEquals("目标", storedStaff().getRealName());

        selfUpdate("{\"age\":1e2}").andExpect(status().isOk());
        assertEquals(100, storedStaff().getAge());

        selfUpdate("{\"realName\":\"本人改名\",\"age\":150,\"phone\":\"021\"}")
                .andExpect(status().isOk());
        User stored = storedStaff();
        assertEquals("本人改名", stored.getRealName());
        assertEquals(150, stored.getAge());
        assertEquals("021", stored.getPhone());
    }
}
