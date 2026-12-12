package com.pandora.server.controller;

import com.pandora.server.schema.Role;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.TaskModule.TaskOrganizationFacts;
import com.pandora.server.services.TaskModule.TaskPermission;
import com.pandora.server.services.TaskService;
import com.pandora.server.services.shared.ConditionalReadRevisions;
import com.pandora.server.tests.TaskTest.TaskFixture;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
import jakarta.servlet.FilterChain;
import java.util.UUID;
import java.util.concurrent.atomic.AtomicInteger;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.mock.web.MockHttpServletResponse;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.util.ReflectionTestUtils;
import static org.junit.jupiter.api.Assertions.*;

@SpringBootTest
@ActiveProfiles("test")
@Import(ModuleTestConfiguration.class)
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
class ConditionalReadMultiInstanceMysqlTest {
    @Autowired JdbcTemplate jdbc;
    @Autowired PermissionService permissions;
    @Autowired TaskPermission taskPermission;
    @Autowired TaskOrganizationFacts organization;
    @Autowired TaskService tasks;
    @Autowired ModuleTestConfiguration.TestUsers users;

    @BeforeEach void setup() { users.enableDatabaseIdentities(jdbc); }
    @AfterEach void cleanup() { users.cleanupDatabase(); }

    private NotificationConditionalGetFilter instance() {
        var revisions = new ConditionalReadRevisions(new JdbcTemplate(jdbc.getDataSource()));
        var gate = new ConditionalReadGate(revisions, permissions, taskPermission, organization);
        var filter = new NotificationConditionalGetFilter();
        ReflectionTestUtils.setField(filter, "gate", gate);
        return filter;
    }

    private MockHttpServletResponse read(NotificationConditionalGetFilter filter, String auth,
                                         String etag, FilterChain chain) throws Exception {
        var request = new MockHttpServletRequest("GET", "/api/tasks");
        request.addHeader("Authorization", auth);
        if (etag != null) request.addHeader("If-None-Match", etag);
        var response = new MockHttpServletResponse();
        filter.doFilter(request, response, chain);
        return response;
    }

    @Test void twoIndependentIndexesObserveCommittedBusinessWrite() throws Exception {
        var owner = users.create(Role.EMPLOYEE);
        var founder = users.create(Role.FOUNDER);
        String original = "before-" + UUID.randomUUID();
        String updated = "after-" + UUID.randomUUID();
        long id = tasks.create(owner.id(), users.inDepartment(owner.id(),
                TaskFixture.createRequest(original, TaskFixture.at(1), TaskFixture.at(5)))).task().id();
        var calls = new AtomicInteger();
        FilterChain chain = (request, response) -> {
            calls.incrementAndGet();
            response.getWriter().write(jdbc.queryForObject("select name from task where id=?", String.class, id));
        };
        var first = instance();
        var second = instance();
        String auth = users.authorization(founder);
        var a = read(first, auth, null, chain);
        String etag = a.getHeader("ETag");
        assertNotNull(etag);
        var b = read(second, auth, etag, chain);
        assertEquals(304, b.getStatus(), "新实例没有索引时先重算，相同正文才可返回304");
        assertEquals(etag, b.getHeader("ETag"));
        assertEquals(2, calls.get(), "新实例即使持有旧ETag也必须执行完整读取");
        assertEquals(304, read(first, auth, etag, chain).getStatus());
        assertEquals(304, read(second, auth, etag, chain).getStatus());
        assertEquals(2, calls.get());
        tasks.edit(owner.id(), id, TaskFixture.editRequest(updated, TaskFixture.at(1), TaskFixture.at(5)));
        for (var filter : new NotificationConditionalGetFilter[]{first, second}) {
            var changed = read(filter, auth, etag, chain);
            assertEquals(200, changed.getStatus());
            assertEquals(updated, changed.getContentAsString());
            assertNotEquals(etag, changed.getHeader("ETag"));
        }
        assertEquals(4, calls.get());
    }

    @Test void secondServiceProcessInvalidatesFirstProcessIndex() throws Exception {
        var founder = users.create(Role.FOUNDER);
        String auth = users.authorization(founder);
        var filter = instance();
        var calls = new AtomicInteger();
        FilterChain chain = (request, response) -> {
            calls.incrementAndGet();
            response.getWriter().write(jdbc.queryForObject("select count(*) from task", Long.class).toString());
        };
        var initial = read(filter, auth, null, chain);
        String etag = initial.getHeader("ETag");
        assertNotNull(etag);
        assertEquals(304, read(filter, auth, etag, chain).getStatus());
        assertEquals(1, calls.get());

        String executable = java.nio.file.Path.of(System.getProperty("java.home"), "bin", "java").toString();
        String classpath = System.getProperty("surefire.test.class.path", System.getProperty("java.class.path"));
        var log = java.nio.file.Files.createTempFile("pandora-conditional-writer-", ".log");
        Process child = null;
        try {
            child = new ProcessBuilder(executable, "-cp", classpath,
                    ConditionalReadSecondProcessWriter.class.getName())
                    .redirectErrorStream(true).redirectOutput(log.toFile()).start();
            assertTrue(child.waitFor(120, java.util.concurrent.TimeUnit.SECONDS), "第二服务进程启动或写入超时");
            assertEquals(0, child.exitValue(), () -> "第二服务进程失败: " + readLog(log));
        } finally {
            if (child != null && child.isAlive()) child.destroyForcibly();
            java.nio.file.Files.deleteIfExists(log);
        }
        var changed = read(filter, auth, etag, chain);
        assertEquals(200, changed.getStatus());
        assertNotEquals(etag, changed.getHeader("ETag"));
        assertEquals(Long.parseLong(initial.getContentAsString()) + 1,
                Long.parseLong(changed.getContentAsString()));
        assertEquals(2, calls.get(), "其他服务进程写入后必须重新计算");
    }

    private static String readLog(java.nio.file.Path log) {
        try { return java.nio.file.Files.readString(log); }
        catch (java.io.IOException e) { return e.toString(); }
    }
}
