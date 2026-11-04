package com.pandora.server.tests;

import com.pandora.server.repositories.TaskRepository;
import com.pandora.server.repositories.TaskUserRepository;
import com.pandora.server.requests.TaskListRow;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.schema.TaskUser;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.data.jpa.test.autoconfigure.DataJpaTest;
import org.springframework.boot.jdbc.test.autoconfigure.AutoConfigureTestDatabase;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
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
 * 任务搜索/日期交集 JPQL 在 SQLite 上的实际执行验证。
 *
 * <p>生产数据库仍是 MySQL；本测试只证明查询语法、参数绑定、闭区间与分页总数
 * 在本机可执行，不替代 MySQL 方言验证。
 */
@DataJpaTest(properties = {
        "spring.config.import=",
        "spring.flyway.enabled=false",
        "spring.jpa.hibernate.ddl-auto=none",
        "spring.jpa.database-platform=org.hibernate.community.dialect.SQLiteDialect",
        "spring.datasource.hikari.maximum-pool-size=2",
        "spring.datasource.hikari.minimum-idle=1",
        "spring.datasource.hikari.pool-name=pandora-q115-sqlite-pool"
})
@AutoConfigureTestDatabase(replace = AutoConfigureTestDatabase.Replace.NONE)
@Sql(statements = {
        "DROP TABLE IF EXISTS task_user",
        "DROP TABLE IF EXISTS app_user",
        "DROP TABLE IF EXISTS task",
        "CREATE TABLE app_user (user_id BIGINT PRIMARY KEY, real_name TEXT, username TEXT, status TEXT)",
        "CREATE TABLE task ("
                + "id INTEGER PRIMARY KEY AUTOINCREMENT, "
                + "name VARCHAR(200) NOT NULL, detail TEXT, "
                + "creator_id BIGINT NOT NULL, "
                + "start_time TIMESTAMP NOT NULL, end_time TIMESTAMP NOT NULL, "
                + "completed_time TIMESTAMP, "
                + "status VARCHAR(16) NOT NULL, "
                + "all_day BOOLEAN NOT NULL DEFAULT 0, "
                + "effective_end_time TIMESTAMP NOT NULL, "
                + "notification_revision BIGINT NOT NULL DEFAULT 0, active_request_notification_id BIGINT, "
                + "created_time TIMESTAMP NOT NULL, "
                + "disabled BOOLEAN NOT NULL DEFAULT 0)",
        "CREATE TABLE task_user ("
                + "id INTEGER PRIMARY KEY AUTOINCREMENT, task_id BIGINT NOT NULL, "
                + "user_id BIGINT NOT NULL, display_order INTEGER, "
                + "disabled BOOLEAN NOT NULL DEFAULT 0, "
                + "UNIQUE (task_id, user_id), UNIQUE (user_id, display_order))"
})
class TaskSearchSqliteTest {

    private static final String DATABASE_URL =
            "jdbc:sqlite:file:task-search-" + UUID.randomUUID() + "?mode=memory&cache=shared";

    @DynamicPropertySource
    static void sqliteDatabase(DynamicPropertyRegistry registry) {
        registry.add("spring.datasource.url", () -> DATABASE_URL);
        registry.add("spring.datasource.driver-class-name", () -> "org.sqlite.JDBC");
    }

    @Autowired
    private TaskRepository repository;
    @Autowired private org.springframework.jdbc.core.JdbcTemplate jdbc;

    @Test void expandedPeopleSearchUsesTheSamePermissionStatusDateAndPageSet() {
        jdbc.execute("ALTER TABLE app_user ADD COLUMN phone TEXT");
        save("一", "正文", TaskStatus.IN_PROGRESS, at(1), at(2));
        save("二", "正文", TaskStatus.IN_PROGRESS, at(2), at(3));
        save("三", "正文", TaskStatus.CLOSED, at(1), at(3));
        jdbc.update("INSERT INTO app_user VALUES (9,'顾言','guyanwork','ENABLED','13812345678')");
        jdbc.update("INSERT INTO task_user(task_id,user_id,disabled) SELECT id,9,0 FROM task");
        var matching = repository.findSearchPeople().stream()
                .filter(p -> com.pandora.server.services.TaskKeywordMatcher.matches(p, "gy"))
                .map(com.pandora.server.requests.TaskSearchPerson::id).toList();
        assertEquals(List.of(9L), matching);
        var first = repository.findSummaryRowsWithPeopleFiltered(List.of(TaskStatus.IN_PROGRESS),
                TaskStatus.IN_PROGRESS, "gy", matching, at(1), at(3),
                businessDayStart(at(1)), businessDayStart(at(4)),
                true, List.of(-1L), List.of(-1L),
                false, false, null, -1L, PageRequest.of(0, 1));
        var second = repository.findSummaryRowsWithPeopleFiltered(List.of(TaskStatus.IN_PROGRESS),
                TaskStatus.IN_PROGRESS, "gy", matching, at(1), at(3),
                businessDayStart(at(1)), businessDayStart(at(4)),
                true, List.of(-1L), List.of(-1L),
                false, false, null, -1L, PageRequest.of(1, 1));
        assertEquals(2, first.getTotalElements());
        assertFalse(first.isLast()); assertTrue(second.isLast());
        assertFalse(first.getContent().get(0).id().equals(second.getContent().get(0).id()));
        assertEquals(0, repository.findSummaryRowsWithPeopleFiltered(List.of(TaskStatus.IN_PROGRESS),
                TaskStatus.IN_PROGRESS, "gy", matching, null, null, null, null,
                false, List.of(-1L), List.of(-1L),
                false, false, null, -1L, PageRequest.of(0, 20)).getTotalElements());
        assertEquals(0, repository.findSummaryRowsWithPeopleFiltered(List.of(TaskStatus.IN_PROGRESS),
                TaskStatus.IN_PROGRESS, "gy", matching, at(10), at(11),
                businessDayStart(at(10)), businessDayStart(at(12)),
                true, List.of(-1L), List.of(-1L),
                false, false, null, -1L, PageRequest.of(0, 20)).getTotalElements());
        jdbc.update("UPDATE app_user SET status='DISABLED'");
        assertTrue(repository.findSearchPeople().isEmpty());
        // Even stale candidate ids cannot bypass the query's active-user predicate.
        assertEquals(0, repository.findSummaryRowsWithPeopleFiltered(List.of(TaskStatus.IN_PROGRESS),
                TaskStatus.IN_PROGRESS, "gy", matching, null, null, null, null,
                true, List.of(-1L), List.of(-1L),
                false, false, null, -1L, PageRequest.of(0, 20)).getTotalElements());
    }

    @Test
    @DisplayName("关联人姓名账号模糊匹配，排除无效关系及停用人员，计数和分页一致")
    void keywordMatchesActiveAssignees() {
        save("包装任务", "打样", TaskStatus.IN_PROGRESS, at(1), at(2));
        save("陈列任务", "制作", TaskStatus.IN_PROGRESS, at(1), at(3));
        jdbc.update("INSERT INTO app_user VALUES (9,'林晓','Lin_Xiao','ENABLED')");
        jdbc.update("INSERT INTO task_user(task_id,user_id,disabled) SELECT id,9,0 FROM task");
        assertEquals(2, query("林", null, null, 0, 1).getTotalElements());
        assertFalse(query("lin_", null, null, 0, 1).isLast());
        assertTrue(query("LIN_", null, null, 1, 1).isLast());
        assertEquals(2, repository.findSummaryRowsFiltered(List.of(TaskStatus.IN_PROGRESS),
                TaskStatus.IN_PROGRESS, "林", null, null, null, null,
                true, List.of(-1L), List.of(-1L),
                false, false, null, -1L, PageRequest.of(0, 1)).getTotalElements());
        assertEquals(0, repository.findSummaryRowsFiltered(List.of(TaskStatus.IN_PROGRESS),
                TaskStatus.IN_PROGRESS, "林", null, null, null, null,
                false, List.of(-1L), List.of(-1L),
                false, false, null, -1L, PageRequest.of(0, 1)).getTotalElements(), "姓名命中不可扩大查看权限");
        assertEquals(0, repository.findSummaryRowsFiltered(List.of(TaskStatus.CLOSED),
                TaskStatus.IN_PROGRESS, "林", null, null, null, null,
                true, List.of(-1L), List.of(-1L),
                false, false, null, -1L, PageRequest.of(0, 1)).getTotalElements(), "状态与关键词仍取交集");
        jdbc.update("UPDATE task_user SET disabled=1 WHERE task_id=(SELECT id FROM task WHERE name='包装任务')");
        assertEquals(1, query("林", null, null, 0, 10).getTotalElements());
        jdbc.update("UPDATE app_user SET status='DISABLED'");
        assertEquals(0, query("林", null, null, 0, 10).getTotalElements());
    }

    @Autowired
    private TaskUserRepository taskUsers;

    @Test
    @DisplayName("关键词在名称/详情内 OR，大小写不敏感，%/_ 是字面量")
    void keywordMatchesNameOrDetailLiterally() {
        save("Alpha 计划", "普通详情", TaskStatus.IN_PROGRESS, at(1), at(2));
        save("普通任务", "包含 ALPHA 说明", TaskStatus.IN_PROGRESS, at(1), at(3));
        save("完成 100%", "普通", TaskStatus.IN_PROGRESS, at(1), at(4));
        save("下划线_a", "普通", TaskStatus.IN_PROGRESS, at(1), at(5));

        assertEquals(2, query("alpha", null, null, 0, 10).getTotalElements());
        assertEquals(1, query("%", null, null, 0, 10).getTotalElements());
        assertEquals(1, query("_", null, null, 0, 10).getTotalElements());
    }

    @Test
    @DisplayName("日期闭区间交集、状态 AND 与分页 total 同源")
    void rangeStatusAndPaginationShareOneSet() {
        save("一", "详情", TaskStatus.IN_PROGRESS, at(1), at(2));
        save("二", "详情", TaskStatus.IN_PROGRESS, at(2), at(3));
        save("三", "详情", TaskStatus.IN_PROGRESS, at(3), at(4));
        save("范围外", "详情", TaskStatus.IN_PROGRESS, at(4), at(5));
        save("已关闭", "详情", TaskStatus.CLOSED, at(2), at(3));

        Page<Task> first = query(null, at(2), at(3), 0, 2);
        Page<Task> second = query(null, at(2), at(3), 1, 2);

        assertEquals(4, first.getTotalElements(), "三项进行中区间相交 + 一项已关闭，状态未限时都计入");
        assertFalse(first.isLast());
        assertTrue(second.isLast());

        Page<Task> inProgress = repository.findSummariesFiltered(
                List.of(TaskStatus.IN_PROGRESS), null, at(2), at(3), PageRequest.of(0, 10));
        assertEquals(3, inProgress.getTotalElements(), "状态与日期在同一集合内 AND");
        assertTrue(inProgress.getContent().stream()
                .allMatch(task -> task.getStatus() == TaskStatus.IN_PROGRESS));
    }

    @Test
    @DisplayName("仅本人关联过滤真实执行：包含创建且关联，排除未通过状态与失效关联，total 同源")
    void associatedOnlyFiltersCreatorStatusAndDisabledRelations() {
        long actor = 1L;
        Task own = save("我创建且被关联", "详情", TaskStatus.IN_PROGRESS, at(1), at(5));
        Task creatorOnly = save("仅我创建", "详情", TaskStatus.IN_PROGRESS, at(1), at(6));
        Task associated = save("我关联的进行中", "详情", TaskStatus.IN_PROGRESS, at(1), at(7), 2L);
        Task pending = save("待审核", "详情", TaskStatus.PENDING_REVIEW, at(1), at(8), 2L);
        Task rejected = save("已驳回", "详情", TaskStatus.REJECTED, at(1), at(9), 2L);
        Task closed = save("我关联的已关闭", "详情", TaskStatus.CLOSED, at(1), at(10), 2L);
        Task disabled = save("失效关联", "详情", TaskStatus.IN_PROGRESS, at(1), at(11), 2L);
        save("未关联", "详情", TaskStatus.IN_PROGRESS, at(1), at(12), 2L);

        link(own, actor);
        link(associated, actor);
        link(pending, actor);
        link(rejected, actor);
        link(closed, actor);
        TaskUser disabledRelation = link(disabled, actor);
        disabledRelation.disable();
        taskUsers.save(disabledRelation);

        Page<TaskListRow> page = repository.findSummaryRowsFiltered(
                List.of(TaskStatus.IN_PROGRESS, TaskStatus.CLOSED),
                TaskStatus.IN_PROGRESS, null, null, null, null, null,
                true, List.of(-1L), List.of(-1L), true, false, null, actor, PageRequest.of(0, 10));

        assertEquals(List.of(own.getId(), associated.getId(), closed.getId()),
                page.getContent().stream().map(TaskListRow::id).toList(),
                "保留本人有效关联且已通过审核的任务，包括本人创建");
        assertEquals(3, page.getTotalElements(), "count 与取页使用同一谓词");
        assertFalse(page.getContent().stream()
                        .anyMatch(row -> row.id().equals(creatorOnly.getId())
                                || row.id().equals(disabled.getId())),
                "仅创建者身份与失效关联都不构成视图条目");
    }

    @Test
    @DisplayName("我的任务与事件类型真实执行：创建或有效关联取并集，事件类型按创建者派生")
    void mineOnlyAndEventTypeFilterInSql() {
        long actor = 1L;
        Task createdByMe = save("我创建的", "详情", TaskStatus.IN_PROGRESS, at(1), at(5), actor);
        Task assignedToMe = save("他人创建并关联我", "详情", TaskStatus.IN_PROGRESS, at(1), at(6), 2L);
        Task unrelated = save("他人创建未关联我", "详情", TaskStatus.IN_PROGRESS, at(1), at(7), 2L);
        Task createdByMeNotLinked = save("我创建但未关联我", "详情", TaskStatus.IN_PROGRESS, at(1), at(8), actor);
        Task disabledRelation = save("失效关联", "详情", TaskStatus.IN_PROGRESS, at(1), at(9), 2L);
        link(assignedToMe, actor);
        TaskUser relation = link(disabledRelation, actor);
        relation.disable();
        taskUsers.save(relation);

        assertEquals(
                List.of(createdByMe.getId(), assignedToMe.getId(), createdByMeNotLinked.getId()),
                ids(mine(actor, true, null)),
                "我的任务含我创建与我有效关联，失效关联不算");
        assertEquals(3, mine(actor, true, null).getTotalElements(), "count 与取页同一谓词");

        assertEquals(List.of(createdByMe.getId(), createdByMeNotLinked.getId()),
                ids(mine(actor, true, "PERSONAL")),
                "个人事件只看我创建");
        assertEquals(List.of(assignedToMe.getId(), unrelated.getId(), disabledRelation.getId()),
                ids(mine(actor, false, "COMPANY")),
                "不限我的任务时，公司事件含他人创建但未关联我的任务");
        assertEquals(List.of(assignedToMe.getId()), ids(mine(actor, true, "COMPANY")),
                "我的任务与公司事件取交集");
        assertEquals(5, rowsPage(0, 20).getTotalElements(), "不传参数时保持既有可见范围口径");
    }

    private Page<TaskListRow> mine(long actor, boolean mineOnly, String eventType) {
        return repository.findSummaryRowsFiltered(
                List.of(TaskStatus.values()), TaskStatus.IN_PROGRESS, null,
                null, null, null, null,
                true, List.of(-1L), List.of(-1L), false, mineOnly, eventType, actor,
                PageRequest.of(0, 20));
    }

    private Page<Task> query(String keyword, Instant start, Instant end, int page, int size) {
        return repository.findSummariesFiltered(
                List.of(TaskStatus.values()), keyword, start, end, PageRequest.of(page, size));
    }

    @Test
    @DisplayName("全天任务按业务日参与日期过滤：原始时分倒挂也不漏查")
    void allDayTasksMatchTheirBusinessDay() {
        // 合法同日全天任务：原始开始 18:00、截止 09:00（时分倒挂），业务日 10-05。
        Task allDay = repository.save(Task.create("全天", "详情", 1L,
                LocalDateTime.of(2026, 10, 5, 18, 0).toInstant(ZoneOffset.ofHours(8)),
                LocalDateTime.of(2026, 10, 5, 9, 0).toInstant(ZoneOffset.ofHours(8)),
                TaskStatus.IN_PROGRESS, at(1), true));
        Task normal = save("普通", "详情", TaskStatus.IN_PROGRESS,
                LocalDateTime.of(2026, 10, 6, 0, 30).toInstant(ZoneOffset.ofHours(8)),
                LocalDateTime.of(2026, 10, 6, 1, 30).toInstant(ZoneOffset.ofHours(8)));

        Page<TaskListRow> noon = rowsTouching(
                LocalDateTime.of(2026, 10, 5, 12, 0).toInstant(ZoneOffset.ofHours(8)));
        assertEquals(List.of(allDay.getId()),
                noon.getContent().stream().map(TaskListRow::id).toList(),
                "原始时刻 18:00–09:00 与 12:00 不相交，但归整后覆盖整天");
        assertEquals(1, noon.getTotalElements(), "count 与数据页使用同一谓词");

        Page<TaskListRow> morning = rowsTouching(
                LocalDateTime.of(2026, 10, 5, 8, 0).toInstant(ZoneOffset.ofHours(8)));
        assertEquals(List.of(allDay.getId()),
                morning.getContent().stream().map(TaskListRow::id).toList(),
                "上午查询同样命中覆盖整天的任务");

        Page<TaskListRow> nextDay = rowsTouching(
                LocalDateTime.of(2026, 10, 6, 1, 0).toInstant(ZoneOffset.ofHours(8)));
        assertEquals(List.of(normal.getId()),
                nextDay.getContent().stream().map(TaskListRow::id).toList(),
                "全天任务不得越界到次日");
    }

    @Test
    @DisplayName("混合全天与普通任务按对外截止排序，跨页顺序一致")
    void ordersByEffectiveDeadlineAcrossPages() {
        Task allDay = saveAllDay("全天 A",
                LocalDateTime.of(2026, 10, 25, 8, 0).toInstant(ZoneOffset.ofHours(8)),
                LocalDateTime.of(2026, 10, 25, 9, 0).toInstant(ZoneOffset.ofHours(8)),
                at(1));
        Task normal = save("普通 B", "详情", TaskStatus.IN_PROGRESS,
                LocalDateTime.of(2026, 10, 25, 8, 0).toInstant(ZoneOffset.ofHours(8)),
                LocalDateTime.of(2026, 10, 25, 10, 0).toInstant(ZoneOffset.ofHours(8)));

        Page<TaskListRow> first = rowsPage(0, 1);
        Page<TaskListRow> second = rowsPage(1, 1);

        assertEquals(List.of(normal.getId()), ids(first),
                "普通任务 10:00 截止早于全天任务当日 23:59:59.999");
        assertEquals(List.of(allDay.getId()), ids(second), "分页后顺序保持一致");
        assertEquals(2, first.getTotalElements());
        assertTrue(first.hasNext(), "首页还有下一页");
        assertTrue(second.isLast(), "第二页是最后一页");
    }

    @Test
    @DisplayName("同日全天任务有效截止相同，按创建时间与 id 兜底而非隐藏时分")
    void allDayTiesFallBackToCreatedTimeAndId() {
        Instant start = LocalDateTime.of(2026, 10, 25, 8, 0).toInstant(ZoneOffset.ofHours(8));
        Instant laterRaw = LocalDateTime.of(2026, 10, 25, 9, 0).toInstant(ZoneOffset.ofHours(8));
        Instant earlierRaw = LocalDateTime.of(2026, 10, 25, 8, 30).toInstant(ZoneOffset.ofHours(8));

        Task older = saveAllDay("全天旧", start, laterRaw, at(1));
        Task newer = saveAllDay("全天新", start, earlierRaw, at(2));

        assertEquals(List.of(newer.getId(), older.getId()), ids(rowsPage(0, 10)),
                "有效截止相同，创建时间新者先");

        Task firstById = saveAllDay("全天同刻一", start, laterRaw, at(3));
        Task secondById = saveAllDay("全天同刻二", start, earlierRaw, at(3));

        List<Long> sameCreated = ids(rowsPage(0, 10));
        assertTrue(sameCreated.indexOf(firstById.getId()) < sameCreated.indexOf(secondById.getId()),
                "创建时间相同则 id 升序，与隐藏的原始时分无关");
    }

    private Task save(String name, String detail, TaskStatus status,
                      Instant start, Instant end) {
        return save(name, detail, status, start, end, 1L);
    }

    /** 全天任务的排序键取结束业务日 23:59:59.999，与服务层写入保持一致。 */
    private Task saveAllDay(String name, Instant start, Instant end, Instant createdTime) {
        Task task = Task.create(name, "详情", 1L, start, end,
                TaskStatus.IN_PROGRESS, createdTime, true);
        task.applyEffectiveEndTime(businessDayStart(end).plusSeconds(86_400).minusMillis(1));
        return repository.save(task);
    }

    private Page<TaskListRow> rowsPage(int page, int size) {
        return repository.findSummaryRowsFiltered(
                List.of(TaskStatus.values()), TaskStatus.IN_PROGRESS, null,
                null, null, null, null,
                true, List.of(-1L), List.of(-1L), false, false, null, -1L, PageRequest.of(page, size));
    }

    private static List<Long> ids(Page<TaskListRow> page) {
        return page.getContent().stream().map(TaskListRow::id).toList();
    }

    private Task save(String name, String detail, TaskStatus status,
                      Instant start, Instant end, long creatorId) {
        return repository.save(Task.create(name, detail, creatorId, start, end, status, at(1)));
    }

    private TaskUser link(Task task, long userId) {
        return taskUsers.save(TaskUser.create(task.getId(), userId));
    }

    private static Instant at(int day) {
        return LocalDateTime.of(2026, 10, day, 9, 0).toInstant(ZoneOffset.ofHours(8));
    }

    /** 业务时区（+08:00）当日 00:00。 */
    private static Instant businessDayStart(Instant instant) {
        return instant.atZone(ZoneOffset.ofHours(8)).toLocalDate()
                .atStartOfDay(ZoneOffset.ofHours(8)).toInstant();
    }

    /** 与 TaskService.list 相同的参数形状：以某一时刻作为起止查询当天。 */
    private Page<TaskListRow> rowsTouching(Instant moment) {
        return repository.findSummaryRowsFiltered(
                List.of(TaskStatus.values()), TaskStatus.IN_PROGRESS, null,
                moment, moment,
                businessDayStart(moment), businessDayStart(moment).plusSeconds(86_400),
                true, List.of(-1L), List.of(-1L), false, false, null, -1L, PageRequest.of(0, 20));
    }
}
