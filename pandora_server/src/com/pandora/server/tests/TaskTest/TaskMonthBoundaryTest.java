package com.pandora.server.tests.TaskTest;

import com.pandora.server.tests.*;

import com.pandora.server.requests.CompletionRateResponse;
import com.pandora.server.schema.TaskStatus;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.time.Instant;
import java.time.YearMonth;

import static com.pandora.server.tests.TaskTest.TaskFixture.员工;
import static org.junit.jupiter.api.Assertions.assertEquals;

/** 完成率的自然月归属按业务固定偏移换算，而不是 UTC 月界。 */
public class TaskMonthBoundaryTest {

    private final TaskFixture fixture = new TaskFixture();

    @Test
    @DisplayName("+08:00 月界：9/30 23:59:59Z 属九月，10/1 00:00+08 属十月")
    void octoberBoundaryUsesBusinessOffset() {
        fixture.repository.seed(1, 员工, TaskStatus.IN_PROGRESS,
                Instant.parse("2026-09-01T00:00:00Z"),
                Instant.parse("2026-09-30T15:59:59Z"),
                Instant.parse("2026-09-01T00:00:00Z"),
                null);
        fixture.repository.seed(2, 员工, TaskStatus.CLOSED,
                Instant.parse("2026-09-01T00:00:00Z"),
                Instant.parse("2026-09-30T16:00:00Z"),
                Instant.parse("2026-09-01T00:00:00Z"),
                Instant.parse("2026-10-01T00:00:00Z"));

        CompletionRateResponse october = fixture.service.completionRate(YearMonth.of(2026, 10));
        CompletionRateResponse september = fixture.service.completionRate(YearMonth.of(2026, 9));

        assertEquals(1, october.executable(), "10/1 00:00+08 的任务计入十月");
        assertEquals(1, october.completed());
        assertEquals(1, september.executable(), "9/30 23:59:59+08 的任务计入九月");
        assertEquals(0, september.completed());
    }

    @Test
    @DisplayName("不传月份取业务时区当前年月，而不是 UTC 当前月")
    void defaultMonthUsesBusinessDate() {
        CompletionRateResponse rate = fixture.service.completionRate(null);
        assertEquals("2026-10", rate.month());
    }
}
