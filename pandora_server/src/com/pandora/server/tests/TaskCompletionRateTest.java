package com.pandora.server.tests;

import com.pandora.server.repositories.TaskRepository;
import com.pandora.server.requests.CompletionRateResponse;
import com.pandora.server.requests.TaskReviewRequest.ReviewDecision;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.services.AdminAuditRecorder;
import com.pandora.server.services.TagProjection;
import com.pandora.server.services.TaskService;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.dao.DataAccessResourceFailureException;

import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.time.YearMonth;

import static com.pandora.server.tests.TaskFixture.创始人;
import static com.pandora.server.tests.TaskFixture.员工;
import static com.pandora.server.tests.TaskFixture.管理员;
import static com.pandora.server.tests.TaskFixture.队长;
import static com.pandora.server.tests.TaskFixture.at;
import static com.pandora.server.tests.TaskFixture.createRequest;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertSame;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 完成率的分子分母口径、月份归属与分母为零的处理。
 *
 * <p>固定时钟为东八区 2026-10-16，因此「当前自然月」是 2026-10 —— 用例不依赖
 * 运行时刻，也就不会在月初或月末的临界时刻偶发失败。
 */
class TaskCompletionRateTest {

    private final TaskFixture fixture = new TaskFixture();

    @Test
    @DisplayName("驳回不增加分子：驳回记已驳回，不计完成")
    void rejectionDoesNotCountAsCompleted() {
        long id = fixture.service.create(员工, createRequest("会被驳回", at(1), at(10))).task().id();
        fixture.service.review(队长, id, ReviewDecision.REJECT);

        CompletionRateResponse rate = fixture.service.completionRate(null);

        assertEquals(0, rate.completed(), "驳回不进分子");
        assertEquals(0, rate.executable(), "待审核与已驳回同时排除在分母之外");
        assertFalse(rate.applicable());
        assertNull(rate.ratePercent(), "分母为零时不显示 0%");
    }

    @Test
    @DisplayName("只有待审核或已驳回时：分母为零并标为不适用，不把它们算作未完成")
    void onlyPendingOrRejectedMeansNotApplicable() {
        fixture.repository.seed(1, 员工, TaskStatus.PENDING_REVIEW, at(1), at(10), at(1), null);
        fixture.repository.seed(2, 员工, TaskStatus.REJECTED, at(1), at(11), at(1), null);

        CompletionRateResponse rate = fixture.service.completionRate(YearMonth.of(2026, 10));

        assertEquals("2026-10", rate.month());
        assertEquals(0, rate.executable());
        assertFalse(rate.applicable());
        assertNull(rate.ratePercent());
    }

    @Test
    @DisplayName("分子分母口径：进行中一条 + 已关闭一条 → 分母 2、分子 1、50%")
    void numeratorCountsOnlyClosedWhileDenominatorCountsExecuting() {
        fixture.repository.seed(1, 员工, TaskStatus.IN_PROGRESS, at(1), at(10), at(1), null);
        fixture.repository.seed(2, 员工, TaskStatus.CLOSED, at(1), at(11), at(1), at(11));

        CompletionRateResponse rate = fixture.service.completionRate(null);

        assertEquals(2, rate.executable());
        assertEquals(1, rate.completed());
        assertTrue(rate.applicable());
        assertEquals(0, new BigDecimal("50.0").compareTo(rate.ratePercent()));
    }

    @Test
    @DisplayName("按截止月份归属：上月创建、本月截止的任务计入本月")
    void tasksAreGroupedByEndTimeNotByCreatedTime() {
        fixture.repository.seed(1, 员工, TaskStatus.CLOSED,
                LocalDateTime.of(2026, 9, 1, 9, 0),
                LocalDateTime.of(2026, 10, 5, 9, 0),
                LocalDateTime.of(2026, 9, 20, 9, 0),
                LocalDateTime.of(2026, 10, 5, 9, 0));

        CompletionRateResponse 十月 = fixture.service.completionRate(YearMonth.of(2026, 10));
        CompletionRateResponse 九月 = fixture.service.completionRate(YearMonth.of(2026, 9));

        assertEquals(1, 十月.executable(), "截止日在本月");
        assertEquals(1, 十月.completed());
        assertEquals(0, 九月.executable(), "创建时间在上月不影响归属");
    }

    @Test
    @DisplayName("跨月切换：不传月份取当前自然月，不用滚动 30 天窗口")
    void defaultMonthIsTheCurrentCalendarMonth() {
        fixture.repository.seed(1, 员工, TaskStatus.IN_PROGRESS,
                LocalDateTime.of(2026, 9, 1, 9, 0),
                LocalDateTime.of(2026, 9, 20, 9, 0),
                LocalDateTime.of(2026, 9, 1, 9, 0),
                null);
        fixture.repository.seed(2, 员工, TaskStatus.IN_PROGRESS, at(1),
                LocalDateTime.of(2026, 10, 31, 9, 0), at(1), null);

        CompletionRateResponse rate = fixture.service.completionRate(null);

        assertEquals("2026-10", rate.month());
        assertEquals(1, rate.executable(), "上月截止的任务不计入本月");
    }

    @Test
    @DisplayName("月末边界：截止时间落在当月最后一刻仍计入当月")
    void lastInstantOfTheMonthStillBelongsToIt() {
        fixture.repository.seed(1, 员工, TaskStatus.IN_PROGRESS, at(1),
                LocalDateTime.of(2026, 10, 31, 23, 59, 59), at(1), null);
        fixture.repository.seed(2, 员工, TaskStatus.IN_PROGRESS, at(1),
                LocalDateTime.of(2026, 11, 1, 0, 0), at(1), null);

        CompletionRateResponse 十月 = fixture.service.completionRate(YearMonth.of(2026, 10));
        CompletionRateResponse 十一月 = fixture.service.completionRate(YearMonth.of(2026, 11));

        assertEquals(1, 十月.executable(), "10-31 23:59:59 属十月");
        assertEquals(1, 十一月.executable(), "11-01 00:00 属十一月，不被十月多算一次");
    }

    @Test
    @DisplayName("四舍五入到一位小数：1/3 报 33.3%")
    void rateIsRoundedToOneDecimal() {
        fixture.repository.seed(1, 员工, TaskStatus.CLOSED, at(1), at(10), at(1), at(10));
        fixture.repository.seed(2, 员工, TaskStatus.IN_PROGRESS, at(1), at(11), at(1), null);
        fixture.repository.seed(3, 员工, TaskStatus.IN_PROGRESS, at(1), at(12), at(1), null);

        CompletionRateResponse rate = fixture.service.completionRate(null);

        assertEquals(3, rate.executable());
        assertEquals(1, rate.completed());
        assertEquals(0, new BigDecimal("33.3").compareTo(rate.ratePercent()));
    }

    @Test
    @DisplayName("公司完成率跨创建者聚合，历史月仍统计全公司")
    void companyRateAggregatesAcrossCreatorsForHistoricalMonth() {
        // 服务入口不接收调用者参数；用不同创建者验证公司聚合不按可见范围或本人收窄。
        fixture.repository.seed(1, 员工, TaskStatus.IN_PROGRESS,
                LocalDateTime.of(2026, 9, 1, 9, 0),
                LocalDateTime.of(2026, 9, 10, 9, 0),
                LocalDateTime.of(2026, 9, 1, 9, 0), null);
        fixture.repository.seed(2, 队长, TaskStatus.CLOSED,
                LocalDateTime.of(2026, 9, 1, 9, 0),
                LocalDateTime.of(2026, 9, 11, 9, 0),
                LocalDateTime.of(2026, 9, 1, 9, 0),
                LocalDateTime.of(2026, 9, 11, 9, 0));
        fixture.repository.seed(3, 管理员, TaskStatus.CLOSED,
                LocalDateTime.of(2026, 9, 1, 9, 0),
                LocalDateTime.of(2026, 9, 12, 9, 0),
                LocalDateTime.of(2026, 9, 1, 9, 0),
                LocalDateTime.of(2026, 9, 12, 9, 0));
        fixture.repository.seed(4, 创始人, TaskStatus.IN_PROGRESS,
                at(1), at(10), at(1), null);

        CompletionRateResponse 九月 = fixture.service.completionRate(YearMonth.of(2026, 9));

        assertEquals("2026-09", 九月.month());
        assertEquals(3, 九月.executable(), "三名创建者的任务都进入公司分母");
        assertEquals(2, 九月.completed(), "两名创建者的已关闭任务都进入公司分子");

        CompletionRateResponse 默认当前月 = fixture.service.completionRate(null);
        assertEquals("2026-10", 默认当前月.month());
        assertEquals(1, 默认当前月.executable(), "默认取东八区当前月，范围仍是全公司");
    }

    @Test
    @DisplayName("仓储依赖失败原样传播，不伪装成零完成率")
    void repositoryFailurePropagatesInsteadOfFabricatingZeroRate() {
        TaskRepository failing = org.mockito.Mockito.mock(TaskRepository.class);
        DataAccessResourceFailureException failure =
                new DataAccessResourceFailureException("completion-rate database unavailable");
        org.mockito.Mockito.when(failing.countByStatusInWindow(
                        org.mockito.ArgumentMatchers.any(), org.mockito.ArgumentMatchers.any(),
                        org.mockito.ArgumentMatchers.any()))
                .thenThrow(failure);
        TaskService service = new TaskService(failing, fixture.taskPermission, fixture.actors,
                fixture.reviewPolicy, fixture.taskUserService, fixture.relationLifecycle,
                fixture.businessTime, new TagProjection(fixture.tagRepository),
                fixture.tagRepository, AdminAuditRecorder.NOOP);

        DataAccessResourceFailureException thrown = assertThrows(
                DataAccessResourceFailureException.class, () -> service.completionRate(null));
        assertSame(failure, thrown);
    }
}
