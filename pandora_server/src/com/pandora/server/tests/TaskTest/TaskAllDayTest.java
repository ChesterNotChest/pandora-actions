package com.pandora.server.tests.TaskTest;

import com.pandora.server.tests.*;

import com.pandora.server.requests.TaskCreateRequest;
import com.pandora.server.requests.TaskDetailResponse;
import com.pandora.server.requests.TaskSummaryResponse;
import com.pandora.server.schema.Task;
import com.pandora.server.services.ApiException;
import com.pandora.server.services.ErrorCode;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.time.Instant;
import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 全天任务的服务层合同。
 *
 * <p>两条事实必须同时成立：数据库里保留客户端提交的原始时刻；读回时按业务日
 * 归整为覆盖整天的值。前者证明「照常存入」，后者证明「前端不需要改读取路径」。
 */
public class TaskAllDayTest {

    /** 固定时钟：东八区 2026-10-16 10:00。 */
    private final TaskFixture fixture = new TaskFixture();

    private static Instant utc(String text) {
        return Instant.parse(text);
    }

    /** 管理员根用户创建必须显式合法部门，关联人必填；保留各用例的日期/全天断言。 */
    private static TaskCreateRequest request(String name, LocalDateTime start,
                                             LocalDateTime end, boolean allDay) {
        return TaskFixture.createRequest(name, start, end,
                List.of(TaskFixture.员工), 10, allDay);
    }

    @Test
    @DisplayName("创建全天任务：库里保留原始时刻，读回覆盖整日")
    void createsAllDayTaskKeepingRawInstants() {
        TaskDetailResponse detail = fixture.service.create(
                TaskFixture.管理员,
                request("全天任务",
                        LocalDateTime.of(2026, 10, 24, 14, 30),
                        LocalDateTime.of(2026, 10, 24, 15, 30),
                        true)).task();

        assertTrue(detail.allDay(), "响应必须带回全天标记");
        assertEquals(utc("2026-10-23T16:00:00Z"), detail.startTime());
        assertEquals(utc("2026-10-24T15:59:59.999Z"), detail.endTime());

        Task stored = fixture.repository.findById(detail.id()).orElseThrow();
        assertTrue(stored.isAllDay());
        assertEquals(utc("2026-10-24T06:30:00Z"), stored.getStartTime(),
                "数据库保存提交值，不做写时归整");
        assertEquals(utc("2026-10-24T07:30:00Z"), stored.getEndTime());
    }

    @Test
    @DisplayName("跨日全天任务覆盖每一天")
    void spansEveryBusinessDay() {
        TaskDetailResponse detail = fixture.service.create(
                TaskFixture.管理员,
                request("跨日全天",
                        LocalDateTime.of(2026, 10, 24, 23, 0),
                        LocalDateTime.of(2026, 10, 26, 1, 0),
                        true)).task();

        assertEquals(utc("2026-10-23T16:00:00Z"), detail.startTime());
        assertEquals(utc("2026-10-26T15:59:59.999Z"), detail.endTime());
    }

    @Test
    @DisplayName("编辑不传 allDay 保持原值，显式 false 才取消")
    void editKeepsAllDayUnlessExplicitlyCleared() {
        TaskDetailResponse created = fixture.service.create(
                TaskFixture.管理员,
                request("全天任务",
                        LocalDateTime.of(2026, 10, 24, 14, 30),
                        LocalDateTime.of(2026, 10, 24, 15, 30),
                        true)).task();

        TaskDetailResponse renamed = fixture.service.edit(
                TaskFixture.管理员, created.id(),
                TaskFixture.editRequest("改了名字",
                        LocalDateTime.of(2026, 10, 24, 14, 30),
                        LocalDateTime.of(2026, 10, 24, 15, 30),
                        null)).task();
        assertTrue(renamed.allDay(), "缺省不能把全天任务改回非全天");
        assertEquals(utc("2026-10-23T16:00:00Z"), renamed.startTime());

        TaskDetailResponse cleared = fixture.service.edit(
                TaskFixture.管理员, created.id(),
                TaskFixture.editRequest("改成非全天",
                        LocalDateTime.of(2026, 10, 24, 14, 30),
                        LocalDateTime.of(2026, 10, 24, 15, 30),
                        false)).task();
        assertFalse(cleared.allDay());
        assertEquals(utc("2026-10-24T06:30:00Z"), cleared.startTime(),
                "取消全天后再按原始时刻返回");
    }

    @Test
    @DisplayName("全天任务按业务日校验：同日不同时分合法，结束日更早被拒绝")
    // 修改输入：改本方法 createRequest 的 "同日逆序时分"、两个 LocalDateTime 和 true；下一条 "结束日更早" 的日期与 true 同样可改。
    // 默认请求字段、详情和 +08:00 时区在 TaskFixture.createRequest 中生成。
    void validatesAllDayRangesByBusinessDay() {
        TaskDetailResponse detail = fixture.service.create(
                TaskFixture.管理员,
                request("同日逆序时分",
                        LocalDateTime.of(2026, 10, 24, 18, 0),
                        LocalDateTime.of(2026, 10, 24, 9, 0),
                        true)).task();
        assertEquals(utc("2026-10-23T16:00:00Z"), detail.startTime(),
                "同一天的不同时分不算逆序，读回仍覆盖整日");

        ApiException failure = assertThrows(ApiException.class, () -> fixture.service.create(
                TaskFixture.管理员,
                request("结束日更早",
                        LocalDateTime.of(2026, 10, 25, 9, 0),
                        LocalDateTime.of(2026, 10, 24, 9, 0),
                        true)));
        assertEquals(ErrorCode.VALIDATION_FAILED, failure.getCode());
        assertEquals("截止日期不能早于开始日期", failure.getFields().get("endTime"));
    }

    @Test
    @DisplayName("只改名称：详情回传的归整边界不覆盖库内原始时分")
    void editingTextOnlyKeepsRawInstants() {
        TaskDetailResponse created = fixture.service.create(
                TaskFixture.管理员,
                request("全天任务",
                        LocalDateTime.of(2026, 10, 24, 14, 30),
                        LocalDateTime.of(2026, 10, 24, 15, 30),
                        true)).task();

        // 前端草稿取自详情（已归整整天），只改名称后把起止原样回传。
        fixture.service.edit(TaskFixture.管理员, created.id(),
                TaskFixture.editRequest("只改名字", created.startTime(), created.endTime(), true));

        Task stored = fixture.repository.findById(created.id()).orElseThrow();
        assertEquals(utc("2026-10-24T06:30:00Z"), stored.getStartTime(),
                "写回时必须沿用库内时分，不能把 00:00 落库");
        assertEquals(utc("2026-10-24T07:30:00Z"), stored.getEndTime());
    }

    @Test
    @DisplayName("改日期：保留库内时分，只替换业务日期")
    void editingDateKeepsStoredMinutes() {
        TaskDetailResponse created = fixture.service.create(
                TaskFixture.管理员,
                request("全天任务",
                        LocalDateTime.of(2026, 10, 24, 14, 30),
                        LocalDateTime.of(2026, 10, 24, 15, 30),
                        true)).task();

        Instant newStart = LocalDateTime.of(2026, 10, 26, 0, 0)
                .toInstant(ZoneOffset.ofHours(8));
        Instant newEnd = LocalDateTime.of(2026, 10, 26, 23, 59, 59, 999_000_000)
                .toInstant(ZoneOffset.ofHours(8));
        fixture.service.edit(TaskFixture.管理员, created.id(),
                TaskFixture.editRequest("改到后天", newStart, newEnd, true));

        Task stored = fixture.repository.findById(created.id()).orElseThrow();
        assertEquals(utc("2026-10-26T06:30:00Z"), stored.getStartTime());
        assertEquals(utc("2026-10-26T07:30:00Z"), stored.getEndTime());
    }

    @Test
    @DisplayName("全天任务改日期保留秒和毫秒，超出毫秒精度的输入被拒绝")
    void allDayDateEditPreservesMillisecondsAndRejectsMicros() {
        TaskDetailResponse created = fixture.service.create(
                TaskFixture.管理员,
                request("精度边界",
                        LocalDateTime.of(2026, 10, 24, 14, 30, 25, 123_000_000),
                        LocalDateTime.of(2026, 10, 24, 15, 30, 45, 987_000_000),
                        true)).task();
        Instant start = utc("2026-10-25T16:00:00Z");
        Instant end = utc("2026-10-26T15:59:59.999Z");
        fixture.service.edit(TaskFixture.管理员, created.id(),
                TaskFixture.editRequest("新日期", start, end, true));
        Task stored = fixture.repository.findById(created.id()).orElseThrow();
        assertEquals(utc("2026-10-26T06:30:25.123Z"), stored.getStartTime());
        assertEquals(utc("2026-10-26T07:30:45.987Z"), stored.getEndTime());
        ApiException failure = assertThrows(ApiException.class, () -> fixture.service.edit(
                TaskFixture.管理员, created.id(),
                TaskFixture.editRequest("不能写入", start.plusNanos(1_000), end, true)));
        assertEquals(ErrorCode.VALIDATION_FAILED, failure.getCode());
        assertTrue(failure.getFields().containsKey("startTime"));
        assertEquals(utc("2026-10-26T06:30:25.123Z"), stored.getStartTime());
    }

    @Test
    @DisplayName("非全天任务读回时刻与提交一致")
    void leavesNormalTasksUntouched() {
        TaskDetailResponse detail = fixture.service.create(
                TaskFixture.管理员,
                request("普通任务",
                        LocalDateTime.of(2026, 10, 24, 9, 0),
                        LocalDateTime.of(2026, 10, 24, 10, 0),
                        false)).task();

        assertFalse(detail.allDay());
        assertEquals(utc("2026-10-24T01:00:00Z"), detail.startTime());
        assertEquals(utc("2026-10-24T02:00:00Z"), detail.endTime());
    }

    @Test
    @DisplayName("列表按对外截止排序：同日普通任务早于全天任务")
    void listOrdersByEffectiveDeadline() {
        fixture.service.create(TaskFixture.管理员,
                request("全天 A",
                        LocalDateTime.of(2026, 10, 25, 8, 0),
                        LocalDateTime.of(2026, 10, 25, 9, 0),
                        true));
        fixture.service.create(TaskFixture.管理员,
                request("普通 B",
                        LocalDateTime.of(2026, 10, 25, 8, 0),
                        LocalDateTime.of(2026, 10, 25, 10, 0),
                        false));

        List<TaskSummaryResponse> items = fixture.service.list(
                TaskFixture.管理员, null, 0, 20).items();

        assertEquals(List.of("普通 B", "全天 A"),
                items.stream().map(TaskSummaryResponse::name).toList(),
                "全天任务的对外截止是当日 23:59:59.999，应排在 10:00 截止的普通任务之后");
    }

    @Test
    @DisplayName("列表摘要按全天标记归整，但不携带标记字段")
    void summariesUseCoveringTimes() {
        fixture.service.create(
                TaskFixture.管理员,
                request("全天任务",
                        LocalDateTime.of(2026, 10, 24, 14, 30),
                        LocalDateTime.of(2026, 10, 24, 15, 30),
                        true));

        TaskSummaryResponse row = fixture.service.list(TaskFixture.管理员, null, 0, 20)
                .items().get(0);
        assertEquals(utc("2026-10-23T16:00:00Z"), row.startTime());
        assertEquals(utc("2026-10-24T15:59:59.999Z"), row.endTime());
    }
}
