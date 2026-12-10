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
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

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
    @Autowired PlatformTransactionManager transactionManager;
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

    @Test void rollbackDoesNotPublishAndOtherInstanceInvalidatesCachedRepresentation() throws Exception {
        var owner = users.create(Role.EMPLOYEE);
        var reviewer = users.create(Role.FOUNDER);
        String auth = users.authorization(reviewer);
        long taskId = tasks.create(owner.id(), users.inDepartment(owner.id(), TaskFixture.createRequest(
                "before-" + UUID.randomUUID(), TaskFixture.at(1), TaskFixture.at(5)))).task().id();
        var initial = http.perform(get("/api/tasks?page=0&size=20").header("Authorization", auth))
                .andReturn().getResponse();
        String etag = initial.getHeader("ETag");
        long revision = jdbc.queryForObject("select revision from conditional_read_revision where scope='tasks'", Long.class);
        new TransactionTemplate(transactionManager).executeWithoutResult(status -> {
            tasks.create(owner.id(), users.inDepartment(owner.id(), TaskFixture.createRequest(
                    "rollback-" + UUID.randomUUID(), TaskFixture.at(1), TaskFixture.at(5))));
            status.setRollbackOnly();
        });
        assertEquals(revision, jdbc.queryForObject("select revision from conditional_read_revision where scope='tasks'", Long.class));
        var unchanged = http.perform(get("/api/tasks?page=0&size=20")
                .header("Authorization", auth).header("If-None-Match", etag)).andReturn().getResponse();
        assertEquals(304, unchanged.getStatus());

        // Model a second process using its own database connection and the same atomic revision protocol.
        try (var connection = jdbc.getDataSource().getConnection()) {
            connection.setAutoCommit(false);
            try (var update = connection.prepareStatement("update task set name=? where id=?")) {
                update.setString(1, "other-instance-change");
                update.setLong(2, taskId);
                assertEquals(1, update.executeUpdate());
            }
            try (var update = connection.prepareStatement(
                    "update conditional_read_revision set revision=revision+1 where scope='tasks'")) {
                assertEquals(1, update.executeUpdate());
            }
            connection.commit();
        }
        var changed = http.perform(get("/api/tasks?page=0&size=20")
                .header("Authorization", auth).header("If-None-Match", etag)).andReturn().getResponse();
        assertEquals(200, changed.getStatus());
        assertTrue(changed.getContentAsString().contains("other-instance-change"));
    }
}
