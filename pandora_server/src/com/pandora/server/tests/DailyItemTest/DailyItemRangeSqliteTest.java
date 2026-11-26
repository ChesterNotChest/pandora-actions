package com.pandora.server.tests.DailyItemTest;

import com.pandora.server.tests.*;

import com.pandora.server.repositories.DailyItemRepository.DailyItemRepository;
import com.pandora.server.requests.DailyItemCreateRequest;
import com.pandora.server.requests.DailyItemView;
import com.pandora.server.services.shared.BusinessTime;
import com.pandora.server.services.DailyItemService;
import jakarta.persistence.EntityManager;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.data.jpa.test.autoconfigure.DataJpaTest;
import org.springframework.boot.jdbc.test.autoconfigure.AutoConfigureTestDatabase;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.jdbc.Sql;

import java.time.Clock;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.List;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 每日事项范围读取的真实 SQL 端点：左闭右开、覆盖相交与空结果。
 *
 * <p>SQLite 只替代测试数据库；Flyway 关闭，表由测试 DDL 建立。这里直接调用
 * {@link DailyItemService#list(long, Instant, Instant)}，由真实仓储执行 JPQL，
 * 不用 mock 冒充范围语义。
 */
@DataJpaTest(properties = {
        "spring.config.import=",
        "spring.flyway.enabled=false",
        "spring.jpa.hibernate.ddl-auto=none",
        "spring.jpa.database-platform=org.hibernate.community.dialect.SQLiteDialect"
})
@AutoConfigureTestDatabase(replace = AutoConfigureTestDatabase.Replace.NONE)
@Sql(statements = {
        "DROP TABLE IF EXISTS daily_item",
        "CREATE TABLE daily_item ("
                + "id INTEGER PRIMARY KEY AUTOINCREMENT, "
                + "owner_id BIGINT NOT NULL, "
                + "content VARCHAR(200) NOT NULL, "
                + "start_time TIMESTAMP NOT NULL, "
                + "end_time TIMESTAMP NOT NULL, "
                + "created_at TIMESTAMP NOT NULL, "
                + "updated_at TIMESTAMP NOT NULL, "
                + "disabled BOOLEAN NOT NULL DEFAULT 0)"
})
class DailyItemRangeSqliteTest {

    private static final String DATABASE_URL = "jdbc:sqlite:file:daily-item-range-"
            + UUID.randomUUID() + "?mode=memory&cache=shared";

    private static final Instant FROM = Instant.parse("2026-11-04T00:00:00.000Z");
    private static final Instant TO = Instant.parse("2026-11-05T00:00:00.000Z");
    private static final long OWNER = 7L;
    private static final long OTHER = 8L;

    @DynamicPropertySource
    static void sqliteDatabase(DynamicPropertyRegistry registry) {
        registry.add("spring.datasource.url", () -> DATABASE_URL);
        registry.add("spring.datasource.driver-class-name", () -> "org.sqlite.JDBC");
    }

    @Autowired
    private EntityManager entityManager;

    private DailyItemService service;

    @BeforeEach
    void setUp() {
        DailyItemRepository repository = new DailyItemRepository(entityManager);
        service = new DailyItemService(repository,
                new BusinessTime(Clock.fixed(FROM, ZoneOffset.UTC), ZoneOffset.UTC));
    }

    @Test
    @DisplayName("范围读取左闭右开：起始端点计入，结束端点由下一区间接收")
    void rangeReadsClosedStartAndOpenEnd() {
        create(OWNER, "ends-at-from", FROM.minusSeconds(3600), FROM);
        create(OWNER, "starts-at-from", FROM, FROM.plusSeconds(3600));
        create(OWNER, "ends-at-to", TO.minusSeconds(3600), TO);
        create(OWNER, "starts-at-to", TO, TO.plusSeconds(3600));
        create(OTHER, "other-owner", FROM, TO);

        List<DailyItemView> result = service.list(OWNER, FROM, TO);

        assertEquals(List.of("ends-at-from", "starts-at-from", "ends-at-to"),
                result.stream().map(DailyItemView::content).toList());
    }

    @Test
    @DisplayName("范围读取没有覆盖项时返回空列表")
    void rangeWithoutMatchingItemsIsEmpty() {
        create(OWNER, "before-window", FROM.minusSeconds(7200), FROM.minusSeconds(3600));

        assertTrue(service.list(OWNER, FROM, TO).isEmpty());
    }

    private void create(long ownerId, String content, Instant start, Instant end) {
        service.create(ownerId, new DailyItemCreateRequest(
                content,
                OffsetDateTime.ofInstant(start, ZoneOffset.UTC),
                OffsetDateTime.ofInstant(end, ZoneOffset.UTC)));
    }
}
