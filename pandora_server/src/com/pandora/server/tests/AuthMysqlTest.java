package com.pandora.server.tests;

import com.pandora.server.repositories.UserRepository;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.User;
import com.pandora.server.services.AuthService;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.transaction.PlatformTransactionManager;
import java.util.Map;
import tools.jackson.databind.ObjectMapper;

import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@SpringBootTest(properties = {"pandora.auth.account-threshold=3", "pandora.auth.source-threshold=50"})
@ActiveProfiles("test")
@AutoConfigureMockMvc
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
class AuthMysqlTest {
    @Autowired MockMvc mvc;
    @Autowired UserRepository users;
    @Autowired JdbcTemplate jdbc;
    @Autowired PlatformTransactionManager transactions;
    @Autowired ObjectMapper json;
    private final String source = "test-" + java.util.UUID.randomUUID();

    private org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder post(String path) {
        return org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post(path)
                .with(request -> { request.setRemoteAddr(source); return request; });
    }

    private long user(Role role) {
        return new TransactionTemplate(transactions).execute(status -> users.create(
                new User("认证测试", 25, role, "+001234", "INTJ"), "test-password".toCharArray()).getId());
    }
    private String body(long id, String password) {
        return json.writeValueAsString(Map.of("userId", id, "password", password));
    }
    private String login(long id, boolean admin) throws Exception {
        String response = mvc.perform(post(admin ? "/api/admin/auth/login" : "/api/auth/login")
                        .contentType(MediaType.APPLICATION_JSON).content(body(id, "test-password")))
                .andExpect(status().isOk()).andReturn().getResponse().getContentAsString();
        return "Bearer " + json.readTree(response).path("data").path("token").asText();
    }

    @Test
    void fourRolesEnterAdminAndEmployeeStillUsesFieldLogin() throws Exception {
        for (Role role : Role.values()) {
            long id = user(role);
            if (role == Role.EMPLOYEE) {
                mvc.perform(post("/api/admin/auth/login").contentType(MediaType.APPLICATION_JSON)
                                .content(body(id, "test-password")))
                        .andExpect(status().isForbidden()).andExpect(jsonPath("$.error.code").value("FORBIDDEN"));
            } else {
                mvc.perform(get("/api/admin/auth/me").header("Authorization", login(id, true)))
                        .andExpect(status().isOk()).andExpect(jsonPath("$.data.role").value(role.name()));
            }
            mvc.perform(get("/api/auth/me").header("Authorization", login(id, false)))
                    .andExpect(status().isOk()).andExpect(jsonPath("$.data.id").value(id))
                    .andExpect(jsonPath("$.data.passwordHash").doesNotExist());
        }
    }

    @Test
    void nextAdminRequestUsesCurrentRoleWhileFieldSessionRemainsValid() throws Exception {
        long id = user(Role.TEAM_LEAD);
        String admin = login(id, true), field = login(id, false);
        jdbc.update("update app_user set role='EMPLOYEE' where id=?", id);
        mvc.perform(get("/api/admin/auth/me").header("Authorization", admin)
                        .header("X-Role", "ADMIN").header("X-User-Id", "1"))
                .andExpect(status().isForbidden());
        mvc.perform(get("/api/auth/me").header("Authorization", field))
                .andExpect(status().isOk()).andExpect(jsonPath("$.data.role").value("EMPLOYEE"));
    }

    @Test
    void fabricatedExpiredRevokedAndDisabledSessionsAreRejected() throws Exception {
        mvc.perform(get("/api/auth/me").header("X-Role", "ADMIN").header("X-User-Id", "1"))
                .andExpect(status().isUnauthorized());
        mvc.perform(get("/api/auth/me").header("Authorization", "Bearer " + "a".repeat(43)))
                .andExpect(status().isUnauthorized());
        long id = user(Role.EMPLOYEE);
        String revoked = login(id, false);
        mvc.perform(post("/api/auth/logout").header("Authorization", revoked)).andExpect(status().isOk());
        mvc.perform(post("/api/auth/logout").header("Authorization", revoked)).andExpect(status().isOk());
        mvc.perform(get("/api/auth/me").header("Authorization", revoked)).andExpect(status().isUnauthorized());
        String expired = login(id, false);
        jdbc.update("update auth_session set expires_at='2000-01-01 00:00:00' where token_digest=?",
                AuthService.digest(expired.substring(7)));
        mvc.perform(get("/api/auth/me").header("Authorization", expired)).andExpect(status().isUnauthorized());
        String disabled = login(id, false);
        jdbc.update("update app_user set status='DISABLED' where id=?", id);
        mvc.perform(get("/api/auth/me").header("Authorization", disabled)).andExpect(status().isUnauthorized());
    }

    @Test
    void credentialFailuresHaveIdenticalResponseAndThrottleSurvivesFailedRequests() throws Exception {
        long id = user(Role.EMPLOYEE), disabled = user(Role.EMPLOYEE);
        jdbc.update("update app_user set status='DISABLED' where id=?", disabled);
        long missingId = Long.MAX_VALUE - java.util.concurrent.ThreadLocalRandom.current().nextLong(1, 1000000000);
        String[] bodies = {body(missingId, "test-password"), body(id, "wrong-password"), body(disabled, "test-password")};
        String expected = null;
        for (String request : bodies) {
            String response = mvc.perform(post("/api/admin/auth/login").contentType(MediaType.APPLICATION_JSON).content(request))
                    .andExpect(status().isUnauthorized()).andReturn().getResponse().getContentAsString();
            if (expected == null) expected = response; else assertEquals(expected, response);
        }
        for (int i = 0; i < 2; i++) {
            mvc.perform(post("/api/auth/login").contentType(MediaType.APPLICATION_JSON).content(body(id, "wrong-password")))
                    .andExpect(status().isUnauthorized());
        }
        mvc.perform(post("/api/auth/login").contentType(MediaType.APPLICATION_JSON).content(body(id, "test-password")))
                .andExpect(status().isTooManyRequests()).andExpect(jsonPath("$.error.code").value("RATE_LIMITED"));
        assertTrue(jdbc.queryForObject("select count(*) from auth_event where outcome='PROTECTION_TRIGGERED'", Integer.class) > 0);
    }

    @Test
    void equalPasswordsUseDifferentSaltsAndTokensAreNotStoredAsCredentials() throws Exception {
        long first = user(Role.EMPLOYEE), second = user(Role.EMPLOYEE);
        String firstHash = jdbc.queryForObject("select password_hash from app_user where id=?", String.class, first);
        String secondHash = jdbc.queryForObject("select password_hash from app_user where id=?", String.class, second);
        assertNotEquals(firstHash, secondHash);
        assertTrue(firstHash.startsWith("pbkdf2-sha256$600000$"));
        assertFalse(firstHash.contains("test-password"));
        String token = login(first, false).substring(7);
        assertEquals(0, jdbc.queryForObject("select count(*) from auth_session where token_digest=?", Integer.class, token));
        assertEquals(1, jdbc.queryForObject("select count(*) from auth_session where token_digest=?", Integer.class, AuthService.digest(token)));
    }
}
