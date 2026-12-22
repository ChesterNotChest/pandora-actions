package com.pandora.server.tests.UserTest;


import com.pandora.server.tests.shared.TestDatabaseFixtures;
import com.pandora.server.tests.shared.OnboardingContractTestSupport;
import com.pandora.server.services.EmployeeContractModule.EmployeeContractAttachments;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.User;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

import java.util.ArrayList;
import java.util.Collections;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/**
 * 登录名大小写敏感的真实 MySQL 合同。
 *
 * <p>不使用内存替身：V22 的列 collation、唯一索引、建号查重、登录命中与
 * 内容搜索都必须在真实 MySQL 8.4 上成立。测试库由调用方显式给出，
 * 缺少 DB 环境变量时直接失败，绝不回退到 localhost:3306。
 */
@SpringBootTest(properties = {
        "spring.config.import=",
        "pandora.ai.base-url=",
        "pandora.ai.api-key=",
        "pandora.ai.model="
})
@AutoConfigureMockMvc
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
public class UsernameCaseSensitivityMysqlTest {

    private static final String ADMIN_PASSWORD = "Q06-admin-pass";

    @DynamicPropertySource
    static void database(DynamicPropertyRegistry properties) {
        String host = required("DB_HOST");
        String port = required("DB_PORT");
        String database = required("TEST_DB_NAME");
        String user = required("DB_USER");
        String password = System.getenv().getOrDefault("DB_PASSWORD", "");

        int portNumber = Integer.parseInt(port);
        if (portNumber < 1 || portNumber > 65535) {
            throw new IllegalStateException("DB_PORT is not a valid TCP port: " + port);
        }
        if (!database.startsWith("pandora_test")) {
            throw new IllegalStateException("TEST_DB_NAME must be an isolated pandora_test database");
        }

        String url = "jdbc:mysql://" + host + ":" + port + "/" + database
                + "?characterEncoding=UTF-8&connectionTimeZone=UTC&forceConnectionTimeZoneToSession=true"
                + "&sslMode=DISABLED&allowPublicKeyRetrieval=true";
        properties.add("spring.datasource.url", () -> url);
        properties.add("spring.datasource.username", () -> user);
        properties.add("spring.datasource.password", () -> password);
    }

    private static String required(String name) {
        String value = System.getenv(name);
        if (value == null || value.isBlank()) {
            throw new IllegalStateException(name + " must be set explicitly for the isolated MySQL test");
        }
        return value;
    }

    @Autowired
    private MockMvc mvc;

    @Autowired
    private ObjectMapper json;

    @Autowired
    private JdbcTemplate jdbc;

    @Autowired
    private UserRepository users;

    @MockitoBean
    private EmployeeContractAttachments attachments;

    @org.junit.jupiter.api.BeforeEach
    void stubOnboarding() {
        OnboardingContractTestSupport.stubPending(attachments);
    }

    private final Set<String> ownedUsernames = new LinkedHashSet<>();
    private Long previousAdminId;

    @AfterEach
    void removeOwnedUsers() {
        if (ownedUsernames.isEmpty()) {
            return;
        }
        TestDatabaseFixtures.requireIsolatedDatabase(jdbc);
        String placeholders = String.join(",", Collections.nCopies(ownedUsernames.size(), "?"));
        Object[] names = ownedUsernames.toArray();
        jdbc.update("delete from auth_session where user_id in "
                + "(select user_id from app_user where username in (" + placeholders + "))", names);
        jdbc.update("delete from employee_contract where user_id in "
                + "(select user_id from app_user where username in (" + placeholders + "))", names);
        jdbc.update("delete from app_user where username in (" + placeholders + ")", names);
        if (previousAdminId != null) {
            jdbc.update("update app_user set position_name='管理员' where user_id=?",
                    previousAdminId);
            previousAdminId = null;
        }
    }

    @Test
    @DisplayName("真实 MySQL：V22 只改 username 列，表默认仍为 unicode_ci")
    void migrationChangesOnlyUsernameCollation() {
        TestDatabaseFixtures.requireIsolatedDatabase(jdbc);

        assertEquals("utf8mb4_bin", jdbc.queryForObject(
                "select COLLATION_NAME from information_schema.COLUMNS "
                        + "where TABLE_SCHEMA = database() and TABLE_NAME = 'app_user' "
                        + "and COLUMN_NAME = 'username'", String.class));
        assertEquals("utf8mb4_unicode_ci", jdbc.queryForObject(
                "select TABLE_COLLATION from information_schema.TABLES "
                        + "where TABLE_SCHEMA = database() and TABLE_NAME = 'app_user'", String.class));
        assertEquals(0, jdbc.queryForObject(
                "select NON_UNIQUE from information_schema.STATISTICS "
                        + "where TABLE_SCHEMA = database() and TABLE_NAME = 'app_user' "
                        + "and INDEX_NAME = 'uk_user_username' and SEQ_IN_INDEX = 1", Integer.class));
        assertEquals(1L, jdbc.queryForObject(
                "select count(*) from flyway_schema_history where version = '22' and success = 1",
                Long.class).longValue());
    }

    @Test
    @DisplayName("真实 MySQL：Admin/admin 建号与登录、错大小写 401、精确重复 409、搜索仍不区分大小写")
    void caseVariantsAreSeparateAccounts() throws Exception {
        String suffix = suffix();
        String admin = seedAdmin(suffix);
        String token = adminToken(admin);

        String mixed = "Admin" + suffix;
        String lower = "admin" + suffix;
        JsonNode mixedCreated = createUser(token, mixed, 200);
        JsonNode lowerCreated = createUser(token, lower, 200);

        JsonNode mixedData = mixedCreated.path("data");
        JsonNode lowerData = lowerCreated.path("data");
        long mixedId = mixedData.path("userId").asLong();
        long lowerId = lowerData.path("userId").asLong();
        assertTrue(mixedId > 0);
        assertTrue(lowerId > 0);
        assertNotEquals(mixedId, lowerId);
        assertEquals(mixed, mixedData.path("username").asText());
        assertEquals(lower, lowerData.path("username").asText());

        String mixedPassword = mixedData.path("initialPassword").asText();
        String lowerPassword = lowerData.path("initialPassword").asText();
        JsonNode mixedLogin = login("/api/auth/login", mixed, mixedPassword, 200);
        JsonNode lowerLogin = login("/api/auth/login", lower, lowerPassword, 200);
        assertEquals(mixedId,
                mixedLogin.path("data").path("user").path("userId").asLong());
        assertEquals(lowerId,
                lowerLogin.path("data").path("user").path("userId").asLong());

        String wrongCase = mixed.toUpperCase(Locale.ROOT);
        assertNotEquals(mixed, wrongCase);
        assertNotEquals(lower, wrongCase);
        JsonNode wrong = login("/api/auth/login", wrongCase, mixedPassword, 401);
        assertFalse(wrong.path("success").asBoolean());
        assertEquals("UNAUTHENTICATED", wrong.path("error").path("code").asText());
        assertEquals("登录信息无效或已过期", wrong.path("error").path("message").asText());
        assertTrue(users.findByUsername(wrongCase).isEmpty());

        JsonNode duplicate = createUser(token, mixed, 409);
        assertFalse(duplicate.path("success").asBoolean());
        assertEquals("STATE_CONFLICT", duplicate.path("error").path("code").asText());
        assertEquals(1, countExact(mixed));
        assertEquals(2, countLower(mixed));

        JsonNode search = search(token, lower);
        List<Long> hitIds = new ArrayList<>();
        search.path("data").path("items").forEach(item -> hitIds.add(item.path("userId").asLong()));
        assertTrue(hitIds.contains(mixedId));
        assertTrue(hitIds.contains(lowerId));
    }

    @Test
    @DisplayName("真实 MySQL：唯一索引按大小写敏感，仅大小写不同可并存")
    void uniqueIndexIsCaseSensitive() {
        TestDatabaseFixtures.requireIsolatedDatabase(jdbc);
        String suffix = suffix();
        String mixed = "IndexCase" + suffix;
        String lower = "indexcase" + suffix;

        insertRaw(mixed);
        insertRaw(lower);
        assertEquals(1, countExact(mixed));
        assertEquals(1, countExact(lower));
        assertEquals(2, countLower(mixed));

        DataIntegrityViolationException duplicate = assertThrows(
                DataIntegrityViolationException.class, () -> insertRaw(mixed));
        assertTrue(duplicate.getMostSpecificCause().getMessage().contains("uk_user_username"));
        assertEquals(2, countLower(mixed));
    }

    private String seedAdmin(String suffix) {
        String username = "q06_admin_" + suffix;
        ownedUsernames.add(username);
        // 单管理员约束：先暂时降级既有管理员，再创建本用例需要登录的管理员；
        // 清理时删除本用例管理员并恢复原管理员，任何时刻最多一个管理员。
        List<Long> admins = jdbc.queryForList(
                "select user_id from app_user where position_name='管理员' "
                        + "and legacy_admin=false order by user_id limit 1",
                Long.class);
        if (!admins.isEmpty()) {
            previousAdminId = admins.get(0);
            jdbc.update("update app_user set position_name='员工' where user_id=?",
                    previousAdminId);
        }
        users.saveWithPassword(new User(username, "Q06管理员", Position.ADMIN), ADMIN_PASSWORD);
        return username;
    }

    private String adminToken(String adminName) throws Exception {
        JsonNode login = login("/api/admin/auth/login", adminName, ADMIN_PASSWORD, 200);
        assertTrue(login.path("success").asBoolean());
        return "Bearer " + login.path("data").path("token").asText();
    }

    private JsonNode createUser(String token, String username, int expectedStatus) throws Exception {
        ownedUsernames.add(username);
        var response = mvc.perform(post("/api/users")
                        .header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(json.writeValueAsString(Map.of(
                                "username", username,
                                "realName", "大小写用户",
                                "idCard", TestIdCards.next(),
                                "contract", OnboardingContractTestSupport.contractPayload()))))
                .andExpect(status().is(expectedStatus))
                .andReturn()
                .getResponse();
        return json.readTree(response.getContentAsByteArray());
    }

    private JsonNode login(String path, String username, String password, int expectedStatus)
            throws Exception {
        var response = mvc.perform(post(path)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(json.writeValueAsString(Map.of(
                                "username", username,
                                "password", password))))
                .andExpect(status().is(expectedStatus))
                .andReturn()
                .getResponse();
        return json.readTree(response.getContentAsByteArray());
    }

    private JsonNode search(String token, String keyword) throws Exception {
        var response = mvc.perform(get("/api/users")
                        .param("keyword", keyword)
                        .header("Authorization", token))
                .andExpect(status().isOk())
                .andReturn()
                .getResponse();
        return json.readTree(response.getContentAsByteArray());
    }

    private void insertRaw(String username) {
        ownedUsernames.add(username);
        jdbc.update("insert into app_user(username, password_hash, real_name, position_name) "
                        + "values (?, 'placeholder', 'Q06原始', '员工')",
                username);
    }

    private int countExact(String username) {
        return jdbc.queryForObject(
                "select count(*) from app_user where username = ?", Integer.class, username);
    }

    private int countLower(String username) {
        return jdbc.queryForObject(
                "select count(*) from app_user where lower(username) = lower(?)",
                Integer.class, username);
    }

    private static String suffix() {
        return UUID.randomUUID().toString().replace("-", "").substring(0, 12);
    }
}
