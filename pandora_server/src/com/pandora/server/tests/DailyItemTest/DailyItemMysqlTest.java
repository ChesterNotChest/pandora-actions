package com.pandora.server.tests.DailyItemTest;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
import com.pandora.server.tests.shared.MutableClock;
import com.pandora.server.tests.shared.TestDatabaseFixtures;


import com.pandora.server.requests.DailyItemCreateRequest;
import com.pandora.server.requests.DailyItemEditRequest;
import com.pandora.server.requests.DailyItemView;
import com.pandora.server.schema.Role;
import com.pandora.server.services.shared.ApiException;
import com.pandora.server.services.DailyItemService;
import com.pandora.server.services.shared.ErrorCode;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.context.annotation.Primary;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;

import java.time.Duration;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.Collections;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;

/** 真实 MySQL 的每日事项范围、审计时刻、角色隔离与逻辑删除。 */
@SpringBootTest
@ActiveProfiles("test")
@Import({ModuleTestConfiguration.class, DailyItemMysqlTest.MutableClockConfig.class})
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
public class DailyItemMysqlTest {

    private static final Instant T1 = Instant.parse("2026-11-04T06:30:45.123Z");
    private static final Instant FROM = Instant.parse("2026-11-04T00:00:00.000Z");
    private static final Instant TO = Instant.parse("2026-11-05T00:00:00.000Z");
    private static final Instant INSIDE = Instant.parse("2026-11-04T12:00:00.000Z");

    @TestConfiguration(proxyBeanMethods = false)
    static class MutableClockConfig {
        @Bean
        @Primary
        MutableClock dailyItemClock() {
            return MutableClock.utc(T1.toString());
        }
    }

    @Autowired
    private DailyItemService service;

    @Autowired
    private ModuleTestConfiguration.TestUsers users;

    @Autowired
    private JdbcTemplate jdbc;

    @Autowired
    private MutableClock clock;

    private final Set<Long> owners = new HashSet<>();

    @BeforeEach
    void resetClock() {
        clock.advance(Duration.between(clock.instant(), T1));
    }

    @AfterEach
    void cleanup() {
        if (owners.isEmpty()) {
            return;
        }
        TestDatabaseFixtures.requireIsolatedDatabase(jdbc);
        String placeholders = String.join(",", Collections.nCopies(owners.size(), "?"));
        jdbc.update("delete from daily_item where owner_id in (" + placeholders + ")",
                owners.toArray());
        owners.clear();
    }

    @Test
    @DisplayName("跨天事项按覆盖范围查询且隔离其他用户")
    void overlappingRangeIncludesSpanningItems() {
        UserFact owner = user(Role.EMPLOYEE);
        UserFact other = user(Role.EMPLOYEE);
        Instant start = FROM.minusSeconds(3600);
        Instant end = FROM.plusSeconds(3600);
        DailyItemCreateRequest spanning = new DailyItemCreateRequest("跨天", OffsetDateTime.ofInstant(start, ZoneOffset.UTC), OffsetDateTime.ofInstant(end, ZoneOffset.UTC));
        service.create(owner.id(), spanning);
        service.create(other.id(), spanning);
        create(owner.id(), "终点", TO);
        assertEquals(List.of("跨天"), service.list(owner.id(), FROM, TO).stream().map(DailyItemView::content).toList());
    }

    @Test
    @DisplayName("范围左闭右开，按开始时刻和 id 稳定升序")
    void rangeIsLeftClosedRightOpenAndSorted() {
        UserFact owner = user(Role.EMPLOYEE);
        create(owner.id(), "from", FROM);
        create(owner.id(), "inside-1", INSIDE);
        create(owner.id(), "inside-2", INSIDE);
        create(owner.id(), "to", TO);

        List<DailyItemView> result = service.list(owner.id(), FROM, TO);
        assertEquals(List.of("from", "inside-1", "inside-2"),
                result.stream().map(DailyItemView::content).toList());
        assertTrue(result.get(1).id() < result.get(2).id(), "同一开始时刻按 id 升序");
        assertEquals(result, service.list(owner.id(), FROM, TO), "同一范围重复读取顺序一致");
        assertEquals(List.of("to"), service.list(owner.id(), TO, TO.plusSeconds(1))
                .stream().map(DailyItemView::content).toList(), "相邻区间接收前一区间的右端点");

        assertEquals(List.of("inside-1", "inside-2"),
                service.list(owner.id(), FROM.plusMillis(1), TO).stream()
                        .map(DailyItemView::content).toList());
        assertEquals(List.of("inside-1", "inside-2"),
                service.list(owner.id(), INSIDE, TO).stream()
                        .map(DailyItemView::content).toList());

        for (int index = 0; index < 45; index++) {
            create(owner.id(), "extra-" + index, INSIDE.plusSeconds(index + 1));
        }
        List<DailyItemView> complete = service.list(owner.id(), FROM, TO);
        assertEquals(48, complete.size(), "范围读取必须返回全部事项，不能按默认页截断");
        assertEquals("extra-44", complete.get(47).content());
    }

    @Test
    @DisplayName("范围不返回他人或已删除事项")
    void rangeExcludesOtherOwnersAndDeletedItems() {
        UserFact owner = user(Role.EMPLOYEE);
        UserFact other = user(Role.EMPLOYEE);
        DailyItemView keep = create(owner.id(), "keep", INSIDE);
        DailyItemView deleted = create(owner.id(), "deleted", INSIDE.plusSeconds(1));
        DailyItemView foreign = create(other.id(), "foreign", INSIDE.plusSeconds(2));

        service.delete(owner.id(), deleted.id());

        List<DailyItemView> mine = service.list(owner.id(), FROM, TO);
        assertEquals(List.of(keep.id()), mine.stream().map(DailyItemView::id).toList());
        assertEquals(List.of("keep"), mine.stream().map(DailyItemView::content).toList());
        assertEquals(List.of(foreign.id()),
                service.list(other.id(), FROM, TO).stream().map(DailyItemView::id).toList());
        assertEquals(List.of("foreign"), service.list(other.id(), FROM, TO)
                .stream().map(DailyItemView::content).toList());
    }

    @Test
    @DisplayName("创建/更新按 UTC 毫秒持久化，created_at 不变、updated_at 精确推进")
    void createAndPatchPersistUtcMillisAndAuditColumns() {
        UserFact owner = user(Role.EMPLOYEE);
        DailyItemView created = create(owner.id(), "original",
                Instant.parse("2026-11-04T14:30:45.123+08:00"));

        Map<String, Object> first = row(created.id());
        assertEquals(owner.id(), ((Number) first.get("owner_id")).longValue());
        assertEquals("original", first.get("content"));
        assertEquals("2026-11-04 06:30:45.123000", first.get("start_time"));
        assertEquals("2026-11-04 06:30:45.123000", first.get("created_at"));
        assertEquals("2026-11-04 06:30:45.123000", first.get("updated_at"));
        assertEquals(0, ((Number) first.get("disabled")).intValue());
        assertEquals(Instant.parse("2026-11-04T06:30:45.123Z"), created.startTime());

        clock.advance(Duration.ofMinutes(1));
        service.edit(owner.id(), created.id(), new DailyItemEditRequest("updated", null));

        Map<String, Object> second = row(created.id());
        assertEquals("updated", second.get("content"));
        assertEquals("2026-11-04 06:30:45.123000", second.get("start_time"));
        assertEquals("2026-11-04 06:30:45.123000", second.get("created_at"));
        assertEquals("2026-11-04 06:31:45.123000", second.get("updated_at"));
        assertEquals(owner.id(), ((Number) second.get("owner_id")).longValue());
        assertEquals(0, ((Number) second.get("disabled")).intValue());
        assertEquals(created.startTime(), service.list(owner.id(), FROM, TO).get(0).startTime());

        Instant moved = Instant.parse("2026-11-04T08:41:52.987Z");
        DailyItemView changedTime = service.edit(owner.id(), created.id(), new DailyItemEditRequest(
                null, OffsetDateTime.ofInstant(moved, ZoneOffset.ofHours(8)),
                OffsetDateTime.ofInstant(moved, ZoneOffset.ofHours(8))));
        assertEquals(moved, changedTime.startTime());
        assertEquals("updated", changedTime.content());
        assertEquals("2026-11-04 08:41:52.987000", row(created.id()).get("start_time"));
        assertEquals(moved, service.list(owner.id(), FROM, TO).get(0).startTime());
    }

    @Test
    @DisplayName("跨 owner 批量修改/删除全部被拒且所有行不变")
    void crossOwnerMutationsAreForbiddenAndLeaveAllRowsUnchanged() {
        UserFact owner = user(Role.EMPLOYEE);
        UserFact other = user(Role.EMPLOYEE);
        DailyItemView first = create(other.id(), "first", INSIDE);
        DailyItemView second = create(other.id(), "second", INSIDE.plusSeconds(1));
        List<Map<String, Object>> before = rows(other.id());

        for (long id : List.of(first.id(), second.id())) {
            assertForbidden(() -> service.edit(owner.id(), id,
                    new DailyItemEditRequest("hacked", null)));
            assertForbidden(() -> service.delete(owner.id(), id));
        }

        assertEquals(before, rows(other.id()));
    }

    @Test
    @DisplayName("主管、管理员、创始人、团队长都只按自己的 owner id 访问")
    void privilegedRolesDoNotBypassOwnership() {
        UserFact owner = user(Role.EMPLOYEE);
        DailyItemView target = create(owner.id(), "private", INSIDE);
        Map<String, Object> before = row(target.id());

        for (Role role : List.of(Role.ADMIN, Role.FOUNDER, Role.DEPARTMENT_HEAD, Role.TEAM_LEAD)) {
            UserFact privileged = user(role);
            DailyItemView own = create(privileged.id(), "own-" + role, INSIDE);
            assertEquals(List.of(own.id()), service.list(privileged.id(), FROM, TO)
                    .stream().map(DailyItemView::id).toList(), role + " 只能读本人事项");
            assertForbidden(() -> service.edit(privileged.id(), target.id(),
                    new DailyItemEditRequest("hacked", null)));
            assertForbidden(() -> service.delete(privileged.id(), target.id()));
            assertEquals(before, row(target.id()), role + " 的越权尝试不改变任何目标列");
        }

        assertEquals(List.of(target.id()),
                service.list(owner.id(), FROM, TO).stream().map(DailyItemView::id).toList());
        assertEquals("private", row(target.id()).get("content"));
        assertEquals(0, ((Number) row(target.id()).get("disabled")).intValue());
    }

    @Test
    @DisplayName("逻辑删除保留物理行、刷新时间并从范围读取消失")
    void deleteKeepsPhysicalRowAndHidesFromRange() {
        UserFact owner = user(Role.EMPLOYEE);
        DailyItemView item = create(owner.id(), "delete-me", INSIDE);

        clock.advance(Duration.ofMinutes(1));
        service.delete(owner.id(), item.id());

        Map<String, Object> row = row(item.id());
        assertEquals(1, ((Number) row.get("disabled")).intValue());
        assertEquals("2026-11-04 06:31:45.123000", row.get("updated_at"));
        assertTrue(service.list(owner.id(), FROM, TO).isEmpty());
        assertNotFound(() -> service.delete(owner.id(), item.id()));
    }

    private UserFact user(Role role) {
        UserFact user = users.create(role);
        owners.add(user.id());
        return user;
    }

    private DailyItemView create(long owner, String content, Instant start) {
        return service.create(owner, new DailyItemCreateRequest(
                content, OffsetDateTime.ofInstant(start, ZoneOffset.UTC)));
    }

    private Map<String, Object> row(long id) {
        return jdbc.queryForMap(
                "select id,owner_id,content,"
                        + "date_format(start_time,'%Y-%m-%d %H:%i:%s.%f') as start_time,"
                        + "date_format(created_at,'%Y-%m-%d %H:%i:%s.%f') as created_at,"
                        + "date_format(updated_at,'%Y-%m-%d %H:%i:%s.%f') as updated_at,"
                        + "case when disabled then 1 else 0 end as disabled "
                        + "from daily_item where id=?",
                id);
    }

    private List<Map<String, Object>> rows(long ownerId) {
        return new ArrayList<>(jdbc.queryForList(
                "select id,owner_id,content,"
                        + "date_format(start_time,'%Y-%m-%d %H:%i:%s.%f') as start_time,"
                        + "date_format(created_at,'%Y-%m-%d %H:%i:%s.%f') as created_at,"
                        + "date_format(updated_at,'%Y-%m-%d %H:%i:%s.%f') as updated_at,"
                        + "case when disabled then 1 else 0 end as disabled "
                        + "from daily_item where owner_id=? order by id",
                ownerId));
    }

    private static void assertForbidden(org.junit.jupiter.api.function.Executable executable) {
        ApiException failure = assertThrows(ApiException.class, executable);
        assertEquals(ErrorCode.FORBIDDEN, failure.getCode());
    }

    private static void assertNotFound(org.junit.jupiter.api.function.Executable executable) {
        ApiException failure = assertThrows(ApiException.class, executable);
        assertEquals(ErrorCode.NOT_FOUND, failure.getCode());
    }
}
