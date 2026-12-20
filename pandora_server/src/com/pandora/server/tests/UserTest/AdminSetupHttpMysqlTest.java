package com.pandora.server.tests.UserTest;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import tools.jackson.databind.ObjectMapper;

import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@EnabledIfEnvironmentVariable(named = "ADMIN_SETUP_HTTP_TEST_DB", matches = "pandora_test_admin_setup_[a-z0-9_]+")
@SpringBootTest(properties = {
        "spring.config.import=",
        "pandora.ai.base-url=",
        "pandora.ai.api-key=",
        "pandora.ai.model=",
        "pandora.bootstrap-admin.username=legacy-fixture",
        "pandora.bootstrap-admin.password=legacy-fixture-password",
        "ADMIN_SETUP_CODE_SHA256=legacy-fixture-code"
})
@AutoConfigureMockMvc
@ActiveProfiles("test")
class AdminSetupHttpMysqlTest {
    private static final String SETUP_PATH = "/api/admin/auth/setup";
    private static final String LOGIN_PATH = "/api/admin/auth/login";

    @Autowired MockMvc mvc;
    @Autowired JdbcTemplate jdbc;
    @Autowired ObjectMapper json;

    @DynamicPropertySource
    static void database(DynamicPropertyRegistry properties) {
        String database = System.getenv("ADMIN_SETUP_HTTP_TEST_DB");
        if (database == null || !database.matches("pandora_test_admin_setup_[a-z0-9_]+")) {
            throw new IllegalStateException("Fresh isolated setup database required");
        }
        String host = System.getenv().getOrDefault("DB_HOST", "127.0.0.1");
        String port = System.getenv().getOrDefault("DB_PORT", "3306");
        properties.add("spring.datasource.url", () -> "jdbc:mysql://" + host + ":" + port + "/" + database
                + "?characterEncoding=UTF-8&connectionTimeZone=UTC&sslMode=DISABLED&allowPublicKeyRetrieval=true");
        properties.add("spring.datasource.username", () -> System.getenv().getOrDefault("DB_USER", "root"));
        properties.add("spring.datasource.password", () -> System.getenv().getOrDefault("DB_PASSWORD", ""));
    }

    @Test
    void emptyApplicationRegistersWithFixedCode() throws Exception {
        assertEquals(0, jdbc.queryForObject("SELECT COUNT(*) FROM app_user", Integer.class));
        mvc.perform(get(SETUP_PATH))
                .andExpect(status().isOk()).andExpect(jsonPath("$.data.pending").value(true));

        mvc.perform(post(SETUP_PATH).contentType(MediaType.APPLICATION_JSON).content(registration("legacy-fixture-code")))
                .andExpect(status().isForbidden());
        assertEquals(0, jdbc.queryForObject("SELECT COUNT(*) FROM app_user", Integer.class));

        mvc.perform(post(SETUP_PATH).contentType(MediaType.APPLICATION_JSON).content(registration("yuyebuhuiting_012")))
                .andExpect(status().isOk());
        assertEquals(0, jdbc.queryForObject("SELECT COUNT(*) FROM employee_contract", Integer.class));
        assertEquals(0, jdbc.queryForObject(
                "SELECT COUNT(*) FROM business_audit_log WHERE action_code='EMPLOYEE_CONTRACT_CREATE'",
                Integer.class));
        mvc.perform(get(SETUP_PATH))
                .andExpect(status().isOk()).andExpect(jsonPath("$.data.pending").value(false));
        mvc.perform(post(LOGIN_PATH).contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsBytes(
                        Map.of("username", "new-fixture-admin", "password", "chosen-fixture-password"))))
                .andExpect(status().isOk()).andExpect(jsonPath("$.data.adminAdmission").value("GRANTED"));
        mvc.perform(post(SETUP_PATH).contentType(MediaType.APPLICATION_JSON).content(registration("yuyebuhuiting_012")))
                .andExpect(status().isConflict());
        assertEquals(1, jdbc.queryForObject(
                "SELECT COUNT(*) FROM app_user WHERE position_name='管理员'", Integer.class));
    }

    private byte[] registration(String code) {
        return json.writeValueAsBytes(Map.of(
                "username", "new-fixture-admin",
                "realName", "测试管理员",
                "password", "chosen-fixture-password",
                "setupCode", code));
    }
}
