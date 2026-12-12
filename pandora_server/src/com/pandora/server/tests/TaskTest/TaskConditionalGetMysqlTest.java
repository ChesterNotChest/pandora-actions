package com.pandora.server.tests.TaskTest;

import com.pandora.server.schema.Role;
import com.pandora.server.services.TaskService;
import com.pandora.server.services.OrganizationPersonnelService;
import com.pandora.server.services.TagService;
import com.pandora.server.requests.TagWrite;
import com.pandora.server.schema.TargetType;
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
import com.pandora.server.controller.NotificationConditionalGetFilter;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.mock.web.MockHttpServletResponse;
import java.util.concurrent.atomic.AtomicInteger;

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
    @Autowired OrganizationPersonnelService personnel;
    @Autowired TagService tags;
    @Autowired ModuleTestConfiguration.TestUsers users;
    @Autowired JdbcTemplate jdbc;
    @Autowired EntityManagerFactory entityManagerFactory;
    @Autowired PlatformTransactionManager transactionManager;
    @Autowired NotificationConditionalGetFilter filter;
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

    @Test void personnelChangeInvalidatesTaskIndexWithoutTaskWrite() throws Exception {
        var owner = users.create(Role.EMPLOYEE);
        var other = users.create(Role.EMPLOYEE);
        var founder = users.create(Role.FOUNDER);
        var admin = users.create(Role.ADMIN);
        long taskId = tasks.create(owner.id(), users.inDepartment(owner.id(), TaskFixture.createRequest(
                "authorization-" + UUID.randomUUID(), TaskFixture.at(1), TaskFixture.at(5)))).task().id();
        String auth = users.authorization(founder);
        var first = http.perform(get("/api/tasks?page=0&size=20").header("Authorization", auth))
                .andReturn().getResponse();
        String etag = first.getHeader("ETag");
        assertEquals(200, first.getStatus());
        assertNotNull(etag);
        var taskBefore = jdbc.queryForMap("select name, status, responsible_user_id, created_time from task where id=?", taskId);
        long taskRevision = jdbc.queryForObject("select revision from conditional_read_revision where scope='tasks'", Long.class);
        long before = jdbc.queryForObject("select revision from conditional_read_revision where scope='authorization'", Long.class);
        personnel.disable(admin, other.id());
        assertEquals(before + 1, jdbc.queryForObject("select revision from conditional_read_revision where scope='authorization'", Long.class));
        assertEquals(taskBefore, jdbc.queryForMap("select name, status, responsible_user_id, created_time from task where id=?", taskId));
        assertEquals(taskRevision, jdbc.queryForObject("select revision from conditional_read_revision where scope='tasks'", Long.class));
        var statistics = entityManagerFactory.unwrap(SessionFactory.class).getStatistics();
        statistics.setStatisticsEnabled(true);
        statistics.clear();
        var revalidated = http.perform(get("/api/tasks?page=0&size=20")
                .header("Authorization", auth).header("If-None-Match", etag)).andReturn().getResponse();
        assertEquals(304, revalidated.getStatus(), "无关人员变更不改变相同正文");
        assertTrue(java.util.Arrays.stream(statistics.getQueries()).anyMatch(q -> q.contains("TaskListRow")),
                "授权修订变化后必须重新执行任务列表查询");
    }

    @Test void departmentArchiveChangesAuthorizedTaskRepresentation() throws Exception {
        var owner = users.create(Role.EMPLOYEE);
        var founder = users.create(Role.FOUNDER);
        var admin = users.create(Role.ADMIN);
        String name = "archived-task-" + UUID.randomUUID();
        long taskId = tasks.create(owner.id(), users.inDepartment(owner.id(), TaskFixture.createRequest(
                name, TaskFixture.at(1), TaskFixture.at(5)))).task().id();
        String auth = users.authorization(founder);
        var first = http.perform(get("/api/tasks?page=0&size=20").header("Authorization", auth))
                .andReturn().getResponse();
        assertEquals(200, first.getStatus());
        assertTrue(first.getContentAsString().contains(name));
        String etag = first.getHeader("ETag");
        assertNotNull(etag);
        Integer department = jdbc.queryForObject("select department_id from task where id=?", Integer.class, taskId);
        personnel.archiveDepartment(admin, department);
        try {
            var changed = http.perform(get("/api/tasks?page=0&size=20")
                    .header("Authorization", auth).header("If-None-Match", etag)).andReturn().getResponse();
            assertEquals(200, changed.getStatus());
            assertNotEquals(etag, changed.getHeader("ETag"));
            assertFalse(changed.getContentAsString().contains(name));
        } finally {
            jdbc.update("update department set status='ENABLED' where dept_id=?", department);
        }
    }

    @Test void changedAssigneesInvalidateTaskRepresentation() throws Exception {
        var owner = users.create(Role.EMPLOYEE);
        var teammate = users.create(Role.EMPLOYEE);
        var founder = users.create(Role.FOUNDER);
        long taskId = tasks.create(owner.id(), users.inDepartment(owner.id(), TaskFixture.createRequest(
                "assignees-" + UUID.randomUUID(), TaskFixture.at(1), TaskFixture.at(5)))).task().id();
        String auth = users.authorization(founder);
        var first = http.perform(get("/api/tasks?page=0&size=20").param("associatedUserId", Long.toString(teammate.id())).header("Authorization", auth))
                .andReturn().getResponse();
        assertEquals(200, first.getStatus());
        String etag = first.getHeader("ETag");
        assertNotNull(etag);
        long before = jdbc.queryForObject("select revision from conditional_read_revision where scope='tasks'", Long.class);
        tasks.replaceAssignees(owner.id(), taskId, java.util.List.of(teammate.id()));
        assertEquals(before + 1, jdbc.queryForObject("select revision from conditional_read_revision where scope='tasks'", Long.class));
        var changed = http.perform(get("/api/tasks?page=0&size=20").param("associatedUserId", Long.toString(teammate.id()))
                .header("Authorization", auth).header("If-None-Match", etag)).andReturn().getResponse();
        assertEquals(200, changed.getStatus());
        assertNotEquals(etag, changed.getHeader("ETag"));
        assertNotEquals(first.getContentAsString(), changed.getContentAsString());
    }

    @Test void taskTagChangeInvalidatesRepresentation() throws Exception {
        var owner = users.create(Role.EMPLOYEE);
        var founder = users.create(Role.FOUNDER);
        long taskId = tasks.create(owner.id(), users.inDepartment(owner.id(), TaskFixture.createRequest(
                "tagged-" + UUID.randomUUID(), TaskFixture.at(1), TaskFixture.at(5)))).task().id();
        var tag = tags.create(founder, new TagWrite("tag-" + UUID.randomUUID(), "#123456"));
        try {
            String auth = users.authorization(founder);
            var first = http.perform(get("/api/tasks?page=0&size=20").header("Authorization", auth))
                    .andReturn().getResponse();
            assertEquals(200, first.getStatus());
            String etag = first.getHeader("ETag");
            assertNotNull(etag);
            long before = jdbc.queryForObject("select revision from conditional_read_revision where scope='tasks'", Long.class);
            tags.mark(owner, TargetType.TASK, taskId, tag.tagId(), true);
            assertEquals(before + 1, jdbc.queryForObject("select revision from conditional_read_revision where scope='tasks'", Long.class));
            var changed = http.perform(get("/api/tasks?page=0&size=20")
                    .header("Authorization", auth).header("If-None-Match", etag)).andReturn().getResponse();
            assertEquals(200, changed.getStatus());
            assertNotEquals(etag, changed.getHeader("ETag"));
            assertTrue(changed.getContentAsString().contains(tag.content()));
        } finally {
            tags.mark(owner, TargetType.TASK, taskId, tag.tagId(), false);
            tags.delete(founder, tag.tagId());
        }
    }

    @Test void taskTagReorderInvalidatesRepresentationAndThenRevalidates() throws Exception {
        var owner = users.create(Role.EMPLOYEE);
        var founder = users.create(Role.FOUNDER);
        long taskId = tasks.create(owner.id(), users.inDepartment(owner.id(), TaskFixture.createRequest(
                "tag-order-" + UUID.randomUUID(), TaskFixture.at(1), TaskFixture.at(5)))).task().id();
        var firstTag = tags.create(founder, new TagWrite("reorder-a-" + UUID.randomUUID(), "#123456"));
        var secondTag = tags.create(founder, new TagWrite("reorder-b-" + UUID.randomUUID(), "#654321"));
        try {
            tags.mark(owner, TargetType.TASK, taskId, firstTag.tagId(), true);
            tags.mark(owner, TargetType.TASK, taskId, secondTag.tagId(), true);

            String auth = users.authorization(founder);
            String creator = Long.toString(owner.id());
            var first = http.perform(get("/api/tasks?page=0&size=20").param("creatorId", creator)
                    .header("Authorization", auth)).andReturn().getResponse();
            assertEquals(200, first.getStatus());
            String etag = first.getHeader("ETag");
            assertNotNull(etag);
            java.util.List<Number> initialOrder = com.jayway.jsonpath.JsonPath.read(
                    first.getContentAsString(), "$.data.items[0].tags[*].tagId");
            assertEquals(java.util.List.of(firstTag.tagId(), secondTag.tagId()),
                    initialOrder.stream().map(Number::longValue).toList());

            long revisionBefore = jdbc.queryForObject(
                    "select revision from conditional_read_revision where scope='tasks'", Long.class);
            tags.reorder(owner, TargetType.TASK, taskId,
                    java.util.List.of(secondTag.tagId(), firstTag.tagId()));
            assertEquals(revisionBefore + 1, jdbc.queryForObject(
                    "select revision from conditional_read_revision where scope='tasks'", Long.class));

            var changed = http.perform(get("/api/tasks?page=0&size=20").param("creatorId", creator)
                    .header("Authorization", auth).header("If-None-Match", etag)).andReturn().getResponse();
            assertEquals(200, changed.getStatus());
            String changedEtag = changed.getHeader("ETag");
            assertNotNull(changedEtag);
            assertNotEquals(etag, changedEtag);
            java.util.List<Number> reordered = com.jayway.jsonpath.JsonPath.read(
                    changed.getContentAsString(), "$.data.items[0].tags[*].tagId");
            assertEquals(java.util.List.of(secondTag.tagId(), firstTag.tagId()),
                    reordered.stream().map(Number::longValue).toList());

            var stable = http.perform(get("/api/tasks?page=0&size=20").param("creatorId", creator)
                    .header("Authorization", auth).header("If-None-Match", changedEtag))
                    .andReturn().getResponse();
            assertEquals(304, stable.getStatus());
            assertEquals(changedEtag, stable.getHeader("ETag"));
            assertEquals("", stable.getContentAsString());
        } finally {
            tags.delete(founder, firstTag.tagId());
            tags.delete(founder, secondTag.tagId());
        }
    }

    @Test void changedTaskDeadlineUpdatesOrderAndEtag() throws Exception {
        var owner = users.create(Role.EMPLOYEE);
        var founder = users.create(Role.FOUNDER);
        String firstName = "order-a-" + UUID.randomUUID();
        String secondName = "order-b-" + UUID.randomUUID();
        long firstId = tasks.create(owner.id(), users.inDepartment(owner.id(), TaskFixture.createRequest(
                firstName, TaskFixture.at(1), TaskFixture.at(5)))).task().id();
        long secondId = tasks.create(owner.id(), users.inDepartment(owner.id(), TaskFixture.createRequest(
                secondName, TaskFixture.at(1), TaskFixture.at(7)))).task().id();
        String auth = users.authorization(founder);
        String person = Long.toString(owner.id());
        var initial = http.perform(get("/api/tasks?page=0&size=20").param("creatorId", person)
                .header("Authorization", auth)).andReturn().getResponse();
        assertEquals(200, initial.getStatus());
        String etag = initial.getHeader("ETag");
        assertNotNull(etag);
        java.util.List<Number> before = com.jayway.jsonpath.JsonPath.read(initial.getContentAsString(), "$.data.items[*].id");
        assertEquals(java.util.List.of(firstId, secondId), before.stream().map(Number::longValue).toList());
        tasks.edit(owner.id(), secondId, TaskFixture.editRequest(secondName, TaskFixture.at(1), TaskFixture.at(2)));
        var changed = http.perform(get("/api/tasks?page=0&size=20").param("creatorId", person)
                .header("Authorization", auth).header("If-None-Match", etag)).andReturn().getResponse();
        assertEquals(200, changed.getStatus());
        assertNotEquals(etag, changed.getHeader("ETag"));
        java.util.List<Number> after = com.jayway.jsonpath.JsonPath.read(changed.getContentAsString(), "$.data.items[*].id");
        assertEquals(java.util.List.of(secondId, firstId), after.stream().map(Number::longValue).toList());
        Number total = com.jayway.jsonpath.JsonPath.read(changed.getContentAsString(), "$.data.total");
        assertEquals(2, total.intValue());
    }

    @Test void concurrentCommitDoesNotRegisterTheEarlierRepresentation() throws Exception {
        var actor = users.create(Role.EMPLOYEE);
        String authorization = users.authorization(actor);
        var invocations = new AtomicInteger();
        jakarta.servlet.FilterChain controlledRead = (request, response) -> {
            if (invocations.incrementAndGet() == 1) {
                try (var connection = jdbc.getDataSource().getConnection();
                     var update = connection.prepareStatement(
                             "update conditional_read_revision set revision=revision+1 where scope='tasks'")) {
                    assertEquals(1, update.executeUpdate());
                } catch (java.sql.SQLException e) { throw new jakarta.servlet.ServletException(e); }
            }
            response.getWriter().write("{\"data\":[]}");
        };
        var first = new MockHttpServletRequest("GET", "/api/tasks");
        first.addHeader("Authorization", authorization);
        first.addParameter("page", "0");
        var initial = new MockHttpServletResponse();
        filter.doFilter(first, initial, controlledRead);
        String etag = initial.getHeader("ETag");
        assertNotNull(etag);
        var second = new MockHttpServletRequest("GET", "/api/tasks");
        second.addHeader("Authorization", authorization);
        second.addHeader("If-None-Match", etag);
        second.addParameter("page", "0");
        var recomputed = new MockHttpServletResponse();
        filter.doFilter(second, recomputed, controlledRead);
        assertEquals(304, recomputed.getStatus());
        assertEquals(2, invocations.get(), "并发提交后必须重新计算旧表示");
        var third = new MockHttpServletRequest("GET", "/api/tasks");
        third.addHeader("Authorization", authorization);
        third.addHeader("If-None-Match", etag);
        third.addParameter("page", "0");
        filter.doFilter(third, new MockHttpServletResponse(), controlledRead);
        assertEquals(2, invocations.get(), "稳定的重新计算结果才可提前返回");
    }
}
