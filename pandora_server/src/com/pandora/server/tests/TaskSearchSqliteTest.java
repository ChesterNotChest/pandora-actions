package com.pandora.server.tests;

import com.pandora.server.repositories.TaskRepository;
import com.pandora.server.requests.TaskListRow;
import com.pandora.server.schema.TaskStatus;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.data.jpa.test.autoconfigure.DataJpaTest;
import org.springframework.boot.jdbc.test.autoconfigure.AutoConfigureTestDatabase;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.jdbc.Sql;

import java.time.Instant;
import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.List;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 任务集合 JPQL 的真实 SQLite 执行：关键词、状态、日期、分页、目标人员、
 * 我的任务、有效关联、归档派生边界与稳定排序。不使用取回后内存筛选。
 */
@DataJpaTest(properties = {
        "spring.config.import=",
        "spring.flyway.enabled=false",
        "spring.jpa.hibernate.ddl-auto=none",
        "spring.jpa.database-platform=org.hibernate.community.dialect.SQLiteDialect",
        "spring.datasource.hikari.maximum-pool-size=2",
        "spring.datasource.hikari.minimum-idle=1",
        "spring.datasource.hikari.pool-name=pandora-task-search-sqlite-pool"
})
@AutoConfigureTestDatabase(replace = AutoConfigureTestDatabase.Replace.NONE)
@Sql(statements = {
        "DROP TABLE IF EXISTS task_pin",
        "CREATE TABLE task_pin (id INTEGER PRIMARY KEY AUTOINCREMENT, user_id BIGINT NOT NULL, "
                + "task_id BIGINT NOT NULL, disabled BOOLEAN NOT NULL DEFAULT 0, "
                + "UNIQUE(user_id,task_id))",
        "DROP TABLE IF EXISTS task_user",
        "DROP TABLE IF EXISTS task",
        "DROP TABLE IF EXISTS app_user",
        "DROP TABLE IF EXISTS department",
        "CREATE TABLE app_user (user_id BIGINT PRIMARY KEY, real_name TEXT, username TEXT, "
                + "phone TEXT, status TEXT, department_id INTEGER, team_id INTEGER)",
        "INSERT INTO app_user VALUES (1,'甲','jia','13800000001','ENABLED',10,NULL)",
        "INSERT INTO app_user VALUES (2,'乙','yi','13800000002','DISABLED',10,NULL)",
        "INSERT INTO app_user VALUES (9,'林晓','lin_xiao','13812345678','ENABLED',10,NULL)",
        "CREATE TABLE department (dept_id INTEGER PRIMARY KEY, dept_name TEXT, leader_id BIGINT, "
                + "status TEXT, created_at TIMESTAMP, updated_at TIMESTAMP)",
        "INSERT INTO department(dept_id,dept_name,status) VALUES (10,'任务部','ENABLED')",
        "INSERT INTO department(dept_id,dept_name,status) VALUES (11,'归档部','DISABLED')",
        "CREATE TABLE task (id INTEGER PRIMARY KEY AUTOINCREMENT, name VARCHAR(200) NOT NULL, "
                + "detail TEXT, creator_id BIGINT NOT NULL, department_id INTEGER NOT NULL, "
                + "responsible_user_id BIGINT NOT NULL, start_time TIMESTAMP NOT NULL, "
                + "end_time TIMESTAMP NOT NULL, completed_time TIMESTAMP, status VARCHAR(16) NOT NULL, "
                + "all_day BOOLEAN NOT NULL DEFAULT 0, effective_end_time TIMESTAMP NOT NULL, "
                + "notification_revision BIGINT NOT NULL DEFAULT 0, "
                + "active_request_notification_id BIGINT, created_time TIMESTAMP NOT NULL)",
        "CREATE TABLE task_user (id INTEGER PRIMARY KEY AUTOINCREMENT, task_id BIGINT NOT NULL, "
                + "user_id BIGINT NOT NULL, display_order INTEGER, disabled BOOLEAN NOT NULL DEFAULT 0, "
                + "UNIQUE (task_id, user_id), UNIQUE (user_id, display_order))"
})
class TaskSearchSqliteTest {

    private static final String DATABASE_URL =
            "jdbc:sqlite:file:task-search-" + UUID.randomUUID() + "?mode=memory&cache=shared";
    private static final ZoneOffset ZONE = ZoneOffset.ofHours(8);

    @DynamicPropertySource
    static void sqliteDatabase(DynamicPropertyRegistry registry) {
        registry.add("spring.datasource.url", () -> DATABASE_URL);
        registry.add("spring.datasource.driver-class-name", () -> "org.sqlite.JDBC");
    }

    @Autowired
    private TaskRepository repository;
    @Autowired
    private JdbcTemplate jdbc;

    @Test
    void expandedPeopleSearchUsesTheSamePermissionStatusDateAndPageSet() {
        long first = task("一", "正文", TaskStatus.IN_PROGRESS, 10, 1, 1,
                at(1), at(2), false, at(1));
        long second = task("二", "正文", TaskStatus.IN_PROGRESS, 10, 1, 1,
                at(2), at(3), false, at(1));
        task("三", "正文", TaskStatus.CLOSED, 10, 1, 1, at(1), at(3), false, at(1));
        link(first, 9);
        link(second, 9);
        List<Long> matching = people("lin");
        assertEquals(List.of(9L), matching);

        var page0 = rowsWithPeople(List.of(TaskStatus.IN_PROGRESS), "lin", matching,
                at(1), at(3), true, 0, 1);
        var page1 = rowsWithPeople(List.of(TaskStatus.IN_PROGRESS), "lin", matching,
                at(1), at(3), true, 1, 1);
        assertEquals(2, page0.getTotalElements());
        assertFalse(page0.isLast());
        assertTrue(page1.isLast());
        assertFalse(page0.getContent().get(0).id().equals(page1.getContent().get(0).id()));
        assertEquals(0, repository.findSummaryRowsFiltered(
                List.of(TaskStatus.IN_PROGRESS), TaskStatus.IN_PROGRESS, "lin",
                true, matching, at(10), at(11), businessStart(at(10)), businessStart(at(12)),
                true, false, false, 10, List.of(-1L), 1L,
                false, false, null, false, false, null, null, null, false, null, PageRequest.of(0, 20))
                .getTotalElements());
    }

    @Test
    void keywordMatchesActiveAssignees() {
        long first = task("包装任务", "打样", TaskStatus.IN_PROGRESS, 10, 1, 1,
                at(1), at(2), false, at(1));
        long second = task("陈列任务", "制作", TaskStatus.IN_PROGRESS, 10, 1, 1,
                at(1), at(3), false, at(1));
        link(first, 9);
        link(second, 9);
        assertEquals(2, rowsWithPeople(List.of(TaskStatus.IN_PROGRESS), "林",
                people("林"), null, null, true, 0, 1).getTotalElements());
        assertEquals(2, rowsWithPeople(List.of(TaskStatus.IN_PROGRESS), "lin_",
                people("lin_"), null, null, true, 0, 10).getTotalElements());
        jdbc.update("UPDATE task_user SET disabled=1 WHERE task_id=?", first);
        assertEquals(1, rowsWithPeople(List.of(TaskStatus.IN_PROGRESS), "林",
                people("林"), null, null, true, 0, 10).getTotalElements());
    }

    @Test
    void keywordMatchesNameOrDetailLiterally() {
        long percent = task("完成100%", "进度", TaskStatus.IN_PROGRESS, 10, 1, 1,
                at(1), at(2), false, at(1));
        long underscore = task("under_score", "详情", TaskStatus.IN_PROGRESS, 10, 1, 1,
                at(1), at(2), false, at(1));
        task("普通任务", "no match", TaskStatus.IN_PROGRESS, 10, 1, 1,
                at(1), at(2), false, at(1));
        assertEquals(List.of(percent), ids(rows(List.of(TaskStatus.IN_PROGRESS), "%", null,
                null, null, 0, 20)));
        assertEquals(List.of(underscore), ids(rows(List.of(TaskStatus.IN_PROGRESS), "under_",
                null, null, null, 0, 20)));
        assertEquals(3, rows(List.of(TaskStatus.IN_PROGRESS), null, null,
                null, null, 0, 20).getTotalElements(), "空白关键词不筛选");
    }

    @Test
    void rangeStatusAndPaginationShareOneSet() {
        long first = task("范围一", "正文", TaskStatus.IN_PROGRESS, 10, 1, 1,
                at(1), at(3), false, at(1));
        long second = task("范围二", "正文", TaskStatus.IN_PROGRESS, 10, 1, 1,
                at(4), at(5), false, at(1));
        long closed = task("范围三", "正文", TaskStatus.CLOSED, 10, 1, 1,
                at(2), at(3), false, at(1));
        var page0 = repository.findSummaryRowsFiltered(
                List.of(TaskStatus.IN_PROGRESS), TaskStatus.IN_PROGRESS, "范围",
                false, List.of(-1L), at(1), at(5), businessStart(at(1)),
                businessStart(at(6)), true, false, false, 10, List.of(-1L), 1L,
                false, false, null, false, false, null, null, null, false, null, PageRequest.of(0, 1));
        var page1 = repository.findSummaryRowsFiltered(
                List.of(TaskStatus.IN_PROGRESS), TaskStatus.IN_PROGRESS, "范围",
                false, List.of(-1L), at(1), at(5), businessStart(at(1)),
                businessStart(at(6)), true, false, false, 10, List.of(-1L), 1L,
                false, false, null, false, false, null, null, null, false, null, PageRequest.of(1, 1));
        assertEquals(2, page0.getTotalElements());
        assertFalse(page0.isLast());
        assertTrue(page1.isLast());
        assertFalse(page0.getContent().get(0).id().equals(page1.getContent().get(0).id()));
        List<Long> paged = new java.util.ArrayList<>(ids(page0));
        paged.addAll(ids(page1));
        assertEquals(List.of(first, second), paged);
        assertFalse(List.of(first, second).contains(closed));
    }

    @Test
    void associatedOnlyFiltersCreatorStatusAndDisabledRelations() {
        long valid = task("有效关联", "正文", TaskStatus.IN_PROGRESS, 10, 1, 1,
                at(1), at(2), false, at(1));
        long disabled = task("失效关联", "正文", TaskStatus.IN_PROGRESS, 10, 1, 1,
                at(1), at(3), false, at(1));
        long completed = task("已完成", "正文", TaskStatus.CLOSED, 10, 1, 1,
                at(1), at(4), false, at(1));
        link(valid, 1);
        link(disabled, 1);
        jdbc.update("UPDATE task_user SET disabled=1 WHERE task_id=?", disabled);
        var page = repository.findSummaryRowsFiltered(
                List.of(TaskStatus.IN_PROGRESS), TaskStatus.IN_PROGRESS, null,
                false, List.of(-1L), null, null, null, null,
                false, false, false, 10, List.of(-1L), 1L,
                true, false, null, false, false, null, null, null, false, null, PageRequest.of(0, 20));
        assertEquals(List.of(valid), ids(page));
    }

    @Test
    void mineOnlyFiltersInSql() {
        long own = task("负责人本人", "正文", TaskStatus.IN_PROGRESS, 10, 9, 1,
                at(1), at(2), false, at(1));
        long associated = task("有效关联", "正文", TaskStatus.IN_PROGRESS, 10, 9, 9,
                at(1), at(2), false, at(1));
        long creatorOnly = task("仅创建", "正文", TaskStatus.IN_PROGRESS, 10, 1, 9,
                at(1), at(2), false, at(1));
        link(associated, 1);
        var page = repository.findSummaryRowsFiltered(
                List.of(TaskStatus.IN_PROGRESS), TaskStatus.IN_PROGRESS, null,
                false, List.of(-1L), null, null, null, null,
                false, false, false, 10, List.of(-1L), 1L,
                false, true, null, false, false, null, null, null, false, null, PageRequest.of(0, 20));
        assertEquals(List.of(own, associated), ids(page));
        assertFalse(ids(page).contains(creatorOnly));
    }

    @Test
    void allDayTasksMatchTheirBusinessDay() {
        long allDay = task("全天", "正文", TaskStatus.IN_PROGRESS, 10, 1, 1,
                Instant.parse("2026-10-05T10:00:00Z"), Instant.parse("2026-10-05T02:00:00Z"),
                true, at(1));
        long normal = task("普通", "正文", TaskStatus.IN_PROGRESS, 10, 1, 1,
                Instant.parse("2026-10-05T02:00:00Z"), Instant.parse("2026-10-05T03:00:00Z"),
                false, at(1));
        jdbc.update("UPDATE task SET effective_end_time=? WHERE id=?",
                new java.sql.Timestamp(businessStart(Instant.parse("2026-10-05T02:00:00Z"))
                        .plusSeconds(86_400).minusMillis(1).toEpochMilli()), allDay);
        var page = repository.findSummaryRowsFiltered(
                List.of(TaskStatus.IN_PROGRESS), TaskStatus.IN_PROGRESS, null,
                false, List.of(-1L), Instant.parse("2026-10-05T00:00:00Z"),
                Instant.parse("2026-10-05T23:59:59.999Z"), businessStart(at(5)),
                businessStart(at(6)), true, false, false, 10, List.of(-1L), 1L,
                false, false, null, false, false, null, null, null, false, null, PageRequest.of(0, 20));
        assertEquals(List.of(normal, allDay), ids(page));
    }

    @Test
    void ordersByEffectiveDeadlineAcrossPages() {
        long first = task("早一", "正文", TaskStatus.IN_PROGRESS, 10, 1, 1,
                at(1), at(2), false, at(1));
        long second = task("早二", "正文", TaskStatus.IN_PROGRESS, 10, 1, 1,
                at(1), at(3), false, at(1));
        long third = task("晚一", "正文", TaskStatus.IN_PROGRESS, 10, 1, 1,
                at(1), at(4), false, at(1));
        long fourth = task("晚二", "正文", TaskStatus.IN_PROGRESS, 10, 1, 1,
                at(1), at(5), false, at(1));
        assertEquals(List.of(first, second), ids(rows(List.of(TaskStatus.IN_PROGRESS), null,
                null, null, null, 0, 2)));
        assertEquals(List.of(third, fourth), ids(rows(List.of(TaskStatus.IN_PROGRESS), null,
                null, null, null, 1, 2)));
    }

    @Test
    void allDayTiesFallBackToCreatedTimeAndId() {
        long older = task("同日全天A", "正文", TaskStatus.IN_PROGRESS, 10, 1, 1,
                at(5), at(6), true, at(1));
        long newer = task("同日全天B", "正文", TaskStatus.IN_PROGRESS, 10, 1, 1,
                at(5), at(6), true, at(2));
        java.sql.Timestamp effective = new java.sql.Timestamp(
                businessStart(at(6)).minusMillis(1).toEpochMilli());
        jdbc.update("UPDATE task SET effective_end_time=? WHERE id IN (?,?)",
                effective, older, newer);
        assertEquals(List.of(newer, older), ids(rows(List.of(TaskStatus.IN_PROGRESS), null,
                null, null, null, 0, 20)));
    }

    private Page<TaskListRow> rows(List<TaskStatus> statuses, String keyword,
                                   List<Long> searchUserIds, Instant start, Instant end,
                                   int page, int size) {
        return repository.findSummaryRowsFiltered(
                statuses, TaskStatus.IN_PROGRESS, keyword,
                searchUserIds != null && !searchUserIds.isEmpty(),
                searchUserIds == null || searchUserIds.isEmpty()
                        ? List.of(-1L) : searchUserIds,
                start, end,
                start == null ? null : businessStart(start),
                end == null ? null : businessStart(end).plusSeconds(86_400),
                true, false, false, 10, List.of(-1L), 1L,
                false, false, null, false, false, null, null, null, false, null, PageRequest.of(page, size));
    }

    private Page<TaskListRow> rowsWithPeople(List<TaskStatus> statuses, String keyword,
                                             List<Long> searchUserIds, Instant start,
                                             Instant end, boolean viewAll, int page, int size) {
        return repository.findSummaryRowsFiltered(
                statuses, TaskStatus.IN_PROGRESS, keyword,
                !searchUserIds.isEmpty(), searchUserIds,
                start, end,
                start == null ? null : businessStart(start),
                end == null ? null : businessStart(end).plusSeconds(86_400),
                viewAll, false, false, 10, List.of(-1L), 1L,
                false, false, null, false, false, null, null, null, false, null, PageRequest.of(page, size));
    }

    private long task(String name, String detail, TaskStatus status, int departmentId,
                      long creatorId, long responsibleId, Instant start, Instant end,
                      boolean allDay, Instant createdTime) {
        long effectiveEnd = allDay
                ? businessStart(end).plusSeconds(86_400).minusMillis(1).toEpochMilli()
                : end.toEpochMilli();
        jdbc.update("INSERT INTO task(name,detail,creator_id,department_id,responsible_user_id,"
                        + "start_time,end_time,status,all_day,effective_end_time,created_time) "
                        + "VALUES (?,?,?,?,?,?,?,?,?,?,?)",
                name, detail, creatorId, departmentId, responsibleId,
                new java.sql.Timestamp(start.toEpochMilli()),
                new java.sql.Timestamp(end.toEpochMilli()),
                status.name(), allDay ? 1 : 0,
                new java.sql.Timestamp(effectiveEnd),
                new java.sql.Timestamp(createdTime.toEpochMilli()));
        return jdbc.queryForObject("SELECT MAX(id) FROM task", Long.class);
    }

    private void link(long taskId, long userId) {
        jdbc.update("INSERT INTO task_user(task_id,user_id,disabled) VALUES (?,?,0)",
                taskId, userId);
    }

    private List<Long> people(String keyword) {
        return repository.findSearchPeople().stream()
                .filter(person -> com.pandora.server.services.TaskKeywordMatcher.matches(
                        person, keyword))
                .map(com.pandora.server.requests.TaskSearchPerson::id).toList();
    }

    private static List<Long> ids(Page<TaskListRow> page) {
        return page.getContent().stream().map(TaskListRow::id).toList();
    }

    private static Instant at(int day) {
        return LocalDateTime.of(2026, 10, day, 9, 0).toInstant(ZONE);
    }

    private static Instant businessStart(Instant instant) {
        return instant.atZone(ZONE).toLocalDate().atStartOfDay().toInstant(ZONE);
    }
}
