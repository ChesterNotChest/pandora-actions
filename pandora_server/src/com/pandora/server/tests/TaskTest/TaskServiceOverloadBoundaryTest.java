package com.pandora.server.tests.TaskTest;

import com.pandora.server.tests.*;

import com.pandora.server.requests.TaskReviewRequest.ReviewDecision;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.services.ApiException;
import com.pandora.server.services.ErrorCode;
import org.junit.jupiter.api.Test;

import java.util.List;

import static com.pandora.server.tests.TaskTest.TaskFixture.at;
import static com.pandora.server.tests.TaskTest.TaskFixture.atInstant;
import static com.pandora.server.tests.TaskTest.TaskFixture.createRequest;
import static org.junit.jupiter.api.Assertions.*;
import com.pandora.server.requests.TaskReviewRequest;
import com.pandora.server.services.TaskService;

/** TaskService 重载入口与组合参数的直接边界断言。 */
public class TaskServiceOverloadBoundaryTest {

    private final TaskFixture fixture = new TaskFixture();

    // 修改输入：改本方法 createRequest("等时任务", at(1), at(1)) 的名称和两个时间；两个时间保持相等以验证端点。
    // 默认请求字段与 at 时间在 TaskFixture 生成。
    @Test void createAcceptsEqualStartAndEndInstantBoundary() {
        var response = fixture.service.create(TaskFixture.员工,
                createRequest("等时任务", at(1), at(1)));

        assertEquals(TaskStatus.PENDING_REVIEW, response.task().status());
        assertEquals(atInstant(1), response.task().startTime());
        assertEquals(atInstant(1), response.task().endTime());
    }

    @Test void listOverloadsAcceptLowerPagingBoundary() {
        long id = fixture.service.create(TaskFixture.员工,
                createRequest("分页边界", at(1), at(5))).task().id();

        var basic = fixture.service.list(TaskFixture.员工, null, 0, 1);
        assertEquals(1, basic.items().size());
        assertEquals(1, basic.total());
        assertTrue(basic.last());

        assertEquals(id, fixture.service.list(TaskFixture.员工, null, null, null, null, 0, 1)
                .items().get(0).id());
        assertEquals(id, fixture.service.list(TaskFixture.员工, null, null, null, null,
                false, 0, 1).items().get(0).id());
        assertEquals(id, fixture.service.list(TaskFixture.员工, null, null, null, null,
                false, null, false, 0, 1).items().get(0).id());
        assertDoesNotThrow(() -> fixture.service.list(TaskFixture.员工, null, 0, 100));
    }

    // 修改输入：改本方法两条 createRequest 的名称/起止，以及 for (int size : new int[]{...}) 的每页数据集。
    // 每页步长为 1，当前取 1/2/50/99/100；改数据集后同步调整条数和末页断言。
    @Test void listPageSizeFivePointValidBoundary() {
        fixture.service.create(TaskFixture.员工, createRequest("分页一", at(1), at(5)));
        fixture.service.create(TaskFixture.员工, createRequest("分页二", at(1), at(6)));

        // 合法区间 [1,100]，step=1 条：min / min+step / 代表性值 / max-step / max。
        for (int size : new int[]{1, 2, 50, 99, 100}) {
            var page = fixture.service.list(TaskFixture.员工, null, 0, size);

            assertEquals(2, page.total(), "size=" + size + " 时 total 仍为过滤后集合总数");
            assertEquals(Math.min(2, size), page.items().size(), "size=" + size);
            assertEquals(size >= 2, page.last(), "size=" + size + " 时末页判据");
        }
    }

    // 修改输入：改本方法 for (int size : new int[]{0, 101}) 的越界每页数据集。
    // 合法区间是 1 到 100，步长 1；改越界值后仍应断言 VALIDATION_FAILED。
    @Test void listPageSizeFivePointOutsideBoundaryRejected() {
        // min-step=0、max+step=101；校验在仓储查询前完成，不读取任何任务。
        for (int size : new int[]{0, 101}) {
            ApiException failure = assertThrows(ApiException.class, () -> fixture.service
                    .list(TaskFixture.员工, null, 0, size));
            assertEquals(ErrorCode.VALIDATION_FAILED, failure.getCode(), "size=" + size);
            assertTrue(failure.getFields().containsKey("size"), "size=" + size);
        }
        assertTrue(fixture.repository.all().isEmpty());
    }

    @Test void replaceAssigneesAcceptsEmptySetBoundary() {
        long id = fixture.service.create(TaskFixture.员工,
                createRequest("清空关联", at(1), at(5))).task().id();
        fixture.service.replaceAssignees(TaskFixture.员工, id, List.of(TaskFixture.队长));

        var cleared = fixture.service.replaceAssignees(TaskFixture.员工, id, List.of());

        assertTrue(cleared.assigneeIds().isEmpty());
        assertTrue(fixture.taskUserService.listAssigneeIds(id).isEmpty());
    }

    // 修改输入：改本方法 for (long invalid : new long[]{0L, -1L}) 的任务编号数据集。
    // 两个值都应是非法或不存在编号；改值后同步调整 NOT_FOUND 断言。
    @Test void detailRejectsInvalidIdentifiersAsNotFound() {
        for (long invalid : new long[]{0L, -1L}) {
            assertEquals(ErrorCode.NOT_FOUND, assertThrows(ApiException.class,
                    () -> fixture.service.detail(TaskFixture.员工, invalid)).getCode());
        }
    }

    // 修改输入：改本方法两处 list(...) 调用中的页码 -1 和每页 101，或改 associatedOnly 布尔值。
    // 当前分别验证页码下界和每页上限；改值后同步调整 fields 断言。
    @Test void associatedOnlyOverloadRejectsInvalidPaging() {
        ApiException page = assertThrows(ApiException.class, () -> fixture.service
                .list(TaskFixture.员工, null, null, null, null, true, -1, 10));
        assertEquals(ErrorCode.VALIDATION_FAILED, page.getCode());
        assertTrue(page.getFields().containsKey("page"));

        ApiException size = assertThrows(ApiException.class, () -> fixture.service
                .list(TaskFixture.员工, null, null, null, null, true, 0, 101));
        assertEquals(ErrorCode.VALIDATION_FAILED, size.getCode());
        assertTrue(size.getFields().containsKey("size"));
    }

    // 修改输入：改本方法 list(...) 中的 associatedOnly=true、目标人员 TaskFixture.员工 和 mineOnly=true。
    // 目标人员与仅本人关联互斥；改参数后同步调整两个 fields 断言。
    @Test void mineOnlyOverloadRejectsAssociatedUserAndAssociatedOnlyTogether() {
        ApiException failure = assertThrows(ApiException.class, () -> fixture.service
                .list(TaskFixture.员工, null, null, null, null, true,
                        TaskFixture.员工, true, 0, 10));
        assertEquals(ErrorCode.VALIDATION_FAILED, failure.getCode());
        assertTrue(failure.getFields().containsKey("associatedUserId"));
        assertTrue(failure.getFields().containsKey("associatedOnly"));
    }

    // 修改输入：改本方法 List.of(...) 中三组 Instant 数组的起止值或空值。
    // 三组分别覆盖只给开始、只给结束和开始晚于结束；改组合后同步调整 fields 断言。
    @Test void rangeOverloadRejectsUnpairedAndReversedBoundsBeforeQuerying() {
        for (var bounds : java.util.List.of(
                new java.time.Instant[]{atInstant(1), null},
                new java.time.Instant[]{null, atInstant(1)},
                new java.time.Instant[]{atInstant(2), atInstant(1)})) {
            ApiException failure = assertThrows(ApiException.class, () -> fixture.service
                    .list(TaskFixture.员工, null, null, bounds[0], bounds[1], 0, 10));
            assertEquals(ErrorCode.VALIDATION_FAILED, failure.getCode());
            assertTrue(failure.getFields().containsKey("rangeStart"));
            assertTrue(failure.getFields().containsKey("rangeEnd"));
        }
        assertTrue(fixture.repository.all().isEmpty());
    }

    // 修改输入：改本方法 createRequest("待审核", at(1), at(5))、两次 review(队长, id, ACCEPT/REJECT, null) 的决定和 null 通知编号。
    // id 由员工创建为待审核任务；改第一次决定会改变第二次冲突前提。
    @Test void reviewOverloadWithoutRequestIdStillAppliesStateMachine() {
        long id = fixture.service.create(TaskFixture.员工,
                createRequest("待审核", at(1), at(5))).task().id();
        assertEquals(TaskStatus.PENDING_REVIEW, fixture.service.detail(TaskFixture.员工, id).status());

        var accepted = fixture.service.review(TaskFixture.队长, id, ReviewDecision.ACCEPT, null);
        assertEquals(TaskStatus.IN_PROGRESS, accepted.status());

        ApiException again = assertThrows(ApiException.class, () -> fixture.service
                .review(TaskFixture.队长, id, ReviewDecision.REJECT, null));
        assertEquals(ErrorCode.STATE_CONFLICT, again.getCode());
    }
}
