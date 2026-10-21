package com.pandora.server.tests;

import com.pandora.server.repositories.TaskRepository;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskStatus;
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
        "DROP TABLE IF EXISTS task",
        "CREATE TABLE task ("
                + "id INTEGER PRIMARY KEY AUTOINCREMENT, "
                + "name VARCHAR(200) NOT NULL, detail TEXT, "
                + "creator_id BIGINT NOT NULL, "
                + "start_time TIMESTAMP NOT NULL, end_time TIMESTAMP NOT NULL, "
                + "completed_time TIMESTAMP, "
                + "status VARCHAR(16) NOT NULL, "
                + "created_time TIMESTAMP NOT NULL, "
                + "disabled BOOLEAN NOT NULL DEFAULT 0)"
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

    private Page<Task> query(String keyword, Instant start, Instant end, int page, int size) {
        return repository.findSummariesFiltered(
                List.of(TaskStatus.values()), keyword, start, end, PageRequest.of(page, size));
    }

    private void save(String name, String detail, TaskStatus status,
                      Instant start, Instant end) {
        repository.save(Task.create(name, detail, 1L, start, end, status, at(1)));
    }

    private static Instant at(int day) {
        return LocalDateTime.of(2026, 10, day, 9, 0).toInstant(ZoneOffset.ofHours(8));
    }
}
