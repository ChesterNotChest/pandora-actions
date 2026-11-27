package com.pandora.server.tests.integration;
import com.pandora.server.tests.TaskTest.TaskFixture;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
import com.pandora.server.tests.shared.SqlCaptureStatementInspector;


import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.requests.TaskCreateRequest;
import com.pandora.server.requests.TaskSummaryResponse;
import com.pandora.server.schema.AccountStatus;
import com.pandora.server.schema.Role;
import com.pandora.server.services.TaskService;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.data.domain.PageRequest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDateTime;
import java.util.List;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import com.pandora.server.schema.TaskStatus;

@SpringBootTest(properties = "spring.jpa.properties.hibernate.session_factory.statement_inspector="
        + "com.pandora.server.tests.shared.SqlCaptureStatementInspector")
@ActiveProfiles("test")
@Import(ModuleTestConfiguration.class)
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
public class LiteralKeywordMysqlTest {
    @Autowired TaskService tasks;
    @Autowired UserRepository people;
    @Autowired ModuleTestConfiguration.TestUsers users;
    @Autowired JdbcTemplate jdbc;
    private static final LocalDateTime START = LocalDateTime.of(2026, 10, 1, 0, 0);
    private static final java.time.Instant START_INSTANT = START.toInstant(java.time.ZoneOffset.ofHours(8));

    @Test
    @Transactional
    void expandedAssigneeKeywordsPreserveAuthorizationAndPaginationOnMysql() {
        // A global admin can match other suites' names for short pinyin initials.
        // Isolate these pagination assertions by a fixture-only time window.
        var start = START.plusYears(200);
        var from = start.toInstant(java.time.ZoneOffset.ofHours(8));
        var until = from.plusSeconds(3 * 86400);
        var admin = users.create(Role.ADMIN);
        var associated = users.create(Role.EMPLOYEE);
        var outsider = users.create(Role.EMPLOYEE);
        String login = "zzperson" + UUID.randomUUID().toString().replace("-", "");
        jdbc.update("update app_user set username=?,real_name='顾言',phone='13812345678' where user_id=?",
                login, associated.id());
        for (int i = 0; i < 2; i++) {
            long task = tasks.create(admin.id(), users.inDepartment(admin.id(), TaskFixture.createRequest("普通任务", "普通正文", start,
                    start.plusDays(i + 1), List.of()))).task().id();
            jdbc.update("insert into task_user(task_id,user_id,disabled) values (?,?,false)", task, associated.id());
        }
        for (String keyword : List.of("guyan", "gy", "顾研", "顾小言", "123456", login.substring(0, login.length()-1) + "x")) {
            var first = tasks.list(admin.id(), null, keyword, from, until, 0, 1);
            assertEquals(2, first.total(), keyword); assertFalse(first.last());
            var second = tasks.list(admin.id(), null, keyword, from, until, 1, 1);
            assertEquals(2, second.total(), keyword); assertTrue(second.last());
            assertNotEquals(first.items().get(0).id(), second.items().get(0).id());
            assertEquals(0, tasks.list(outsider.id(), null, keyword, from, until, 0, 20).total());
        }
        assertEquals(0, tasks.list(admin.id(), List.of(com.pandora.server.schema.TaskStatus.CLOSED),
                "guyan", from, until, 0, 20).total());
        assertEquals(0, tasks.list(admin.id(), null, "guyan", from.plusSeconds(10 * 86400),
                from.plusSeconds(11 * 86400), 0, 20).total());
        jdbc.update("update task_user set disabled=true where user_id=?", associated.id());
        assertEquals(0, tasks.list(admin.id(), null, "guyan", from, until, 0, 20).total());
        jdbc.update("update task_user set disabled=false where user_id=?", associated.id());
        jdbc.update("update app_user set status='DISABLED' where user_id=?", associated.id());
        assertEquals(0, tasks.list(admin.id(), null, "guyan", from, until, 0, 20).total());
    }

    @Test
    @Transactional
    void taskSearchTreatsWildcardCharactersLiterally() {
        var admin = users.create(Role.ADMIN);
        String prefix = UUID.randomUUID().toString();
        for (String symbol : List.of("%", "_", "\\")) {
            String literal = prefix + symbol;
            long expected = tasks.create(admin.id(), users.inDepartment(admin.id(), TaskFixture.createRequest(literal,
                    "literal keyword", START, START.plusDays(1), List.of()))).task().id();
            tasks.create(admin.id(), users.inDepartment(admin.id(), TaskFixture.createRequest(prefix + "other",
                    "literal keyword", START, START.plusDays(1), List.of())));
            SqlCaptureStatementInspector.clear();
            assertEquals(List.of(expected), tasks.list(admin.id(), null, literal,
                    null, null, 0, 20).items().stream().map(TaskSummaryResponse::id).toList());
            assertSummarySelect("task", "detail", "completed_time", "disabled");
        }
    }

    @Test
    @Transactional
    void userSearchTreatsWildcardCharactersLiterally() {
        String prefix = UUID.randomUUID().toString();
        for (String symbol : List.of("%", "_", "\\")) {
            String literal = prefix + symbol;
            String login = UUID.randomUUID().toString();
            jdbc.update("insert into app_user(username,password_hash,real_name,position_name) values (?,'fixture',?,'员工')", login, literal);
            jdbc.update("insert into app_user(username,password_hash,real_name,position_name) values (?,'fixture',?,'员工')", UUID.randomUUID().toString(), prefix + "other");
            SqlCaptureStatementInspector.clear();
            var page = people.searchByStatus(AccountStatus.ENABLED, literal, PageRequest.of(0, 20));
            assertEquals(1, page.getTotalElements());
            assertEquals(login, page.getContent().get(0).username());
            assertSummarySelect("app_user", "password_hash", "created_at", "updated_at");
        }
    }

    @Test
    @Transactional
    void detailOnlyKeywordStillFiltersAndCountsBeforePagination() {
        var admin = users.create(Role.ADMIN);
        String keyword = UUID.randomUUID().toString();
        long first = tasks.create(admin.id(), users.inDepartment(admin.id(), TaskFixture.createRequest("First", keyword,
                START, START.plusDays(1), List.of()))).task().id();
        tasks.create(admin.id(), users.inDepartment(admin.id(), TaskFixture.createRequest("Second", keyword,
                START, START.plusDays(2), List.of())));
        tasks.create(admin.id(), users.inDepartment(admin.id(), TaskFixture.createRequest("Outside", keyword,
                START.plusDays(5), START.plusDays(6), List.of())));
        SqlCaptureStatementInspector.clear();
        var page = tasks.list(admin.id(), null, keyword, START_INSTANT,
                START_INSTANT.plus(3, java.time.temporal.ChronoUnit.DAYS), 0, 1);
        assertEquals(2, page.total());
        assertEquals(first, page.items().get(0).id());
        assertSummarySelect("task", "detail", "completed_time", "disabled");
        assertTrue(SqlCaptureStatementInspector.statements().stream()
                .anyMatch(sql -> sql.toLowerCase(java.util.Locale.ROOT).startsWith("select count(")));
    }

    private static void assertSummarySelect(String table, String... excludedColumns) {
        var selects = SqlCaptureStatementInspector.statements().stream()
                .map(sql -> sql.toLowerCase(java.util.Locale.ROOT))
                .filter(sql -> sql.startsWith("select ") && !sql.startsWith("select count("))
                .filter(sql -> sql.contains(" from " + table + " "))
                .toList();
        assertFalse(selects.isEmpty(), "Expected actual summary SELECT for " + table);
        for (String sql : selects) {
            String selected = sql.substring(0, sql.indexOf(" from "));
            for (String column : excludedColumns) {
                assertFalse(selected.contains("." + column), "Unexpected summary column: " + selected);
            }
        }
    }

}
