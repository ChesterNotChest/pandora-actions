package com.pandora.server.tests.TaskTest;

import com.pandora.server.schema.Role;
import com.pandora.server.services.TaskService;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import jakarta.persistence.EntityManagerFactory;
import org.hibernate.SessionFactory;

import java.util.UUID;
import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
@Import(ModuleTestConfiguration.class)
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
class TaskConditionalGetMysqlTest {
    @Autowired MockMvc http;
    @Autowired TaskService tasks;
    @Autowired ModuleTestConfiguration.TestUsers users;
    @Autowired JdbcTemplate jdbc;
    @Autowired EntityManagerFactory entityManagerFactory;
    @BeforeEach void setup() { users.enableDatabaseIdentities(jdbc); }
    @AfterEach void cleanup() { users.cleanupDatabase(); }

    @Test void fullAuthorizedRepresentationsRevalidateAndChange() throws Exception {
        var owner = users.create(Role.EMPLOYEE);
        var reviewer = users.create(Role.FOUNDER);
        String auth = users.authorization(reviewer);
        var statistics = entityManagerFactory.unwrap(SessionFactory.class).getStatistics();
        statistics.setStatisticsEnabled(true);
        statistics.clear();
        var first = http.perform(get("/api/tasks?page=0&size=20").header("Authorization", auth))
                .andReturn().getResponse();
        assertEquals(200, first.getStatus());
        String etag = first.getHeader("ETag");
        assertNotNull(etag);
        assertTrue(java.util.Arrays.stream(statistics.getQueries())
                .anyMatch(query -> query.contains("TaskListRow")), "首次读取必须记录真实列表查询");
        statistics.clear();
        var unchanged = http.perform(get("/api/tasks?page=0&size=20")
                .header("Authorization", auth).header("If-None-Match", etag)).andReturn().getResponse();
        assertEquals(304, unchanged.getStatus());
        assertEquals("", unchanged.getContentAsString());
        assertTrue(java.util.Arrays.stream(statistics.getQueries())
                .noneMatch(query -> query.contains("TaskListRow")),
                "稳定命中不得再次执行任务列表查询");
        tasks.create(owner.id(), users.inDepartment(owner.id(), TaskFixture.createRequest(
                "conditional-task-" + UUID.randomUUID(), TaskFixture.at(1), TaskFixture.at(5))));
        var changed = http.perform(get("/api/tasks?page=0&size=20")
                .header("Authorization", auth).header("If-None-Match", etag)).andReturn().getResponse();
        assertEquals(200, changed.getStatus());
        assertNotEquals(etag, changed.getHeader("ETag"));
        var unauthorized = http.perform(get("/api/tasks?page=0&size=20")
                .header("If-None-Match", etag)).andReturn().getResponse();
        assertEquals(401, unauthorized.getStatus());
        assertNull(unauthorized.getHeader("ETag"));
    }
}
