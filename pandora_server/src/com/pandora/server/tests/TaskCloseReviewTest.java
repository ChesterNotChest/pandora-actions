package com.pandora.server.tests;

import com.pandora.server.requests.TaskReviewRequest.ReviewDecision;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.services.ApiException;
import com.pandora.server.services.ErrorCode;
import org.junit.jupiter.api.Test;
import java.util.List;
import static com.pandora.server.tests.TaskFixture.*;
import static org.junit.jupiter.api.Assertions.*;

class TaskCloseReviewTest {
    private final TaskFixture fixture = new TaskFixture();

    private long executingTask() {
        long id = fixture.service.create(员工, createRequest("关闭申请", at(1), at(5))).task().id();
        // 待审核期间先设好关联人：接受之后再改关联人算编辑，会把任务送回待审核。
        fixture.service.replaceAssignees(员工, id, List.of(队长));
        fixture.service.review(队长, id, ReviewDecision.ACCEPT);
        return id;
    }

    // 修改输入：改本方法 executingTask 准备的任务内容与关联人，以及 terminate 的员工编号、review 的队长编号和 ACCEPT。
    // executingTask 中的 createRequest、replaceAssignees、review 参数在本文件内；默认任务请求在 TaskFixture 生成。
    @Test void approvalClosesOnlyAfterReviewAndPreservesRelations() {
        long id = executingTask();
        var pending = fixture.service.terminate(员工, id);
        assertEquals(TaskStatus.TO_BE_CLOSED, pending.status());
        assertNull(pending.completedTime());
        assertEquals(0, fixture.service.completionRate(null).completed());
        assertEquals(1, fixture.service.completionRate(null).executable());
        var closed = fixture.service.review(队长, id, ReviewDecision.ACCEPT);
        assertEquals(TaskStatus.CLOSED, closed.status());
        assertNotNull(closed.completedTime());
        assertEquals(pending.assigneeIds(), closed.assigneeIds());
        assertEquals(1, fixture.service.completionRate(null).completed());
        conflict(() -> fixture.service.review(队长, id, ReviewDecision.REJECT));
        assertEquals(closed, fixture.service.detail(队长, id));
    }

    // 修改输入：改本方法 executingTask 的任务内容与关联人，以及 terminate 的员工编号、review 的队长编号和 REJECT。
    // executingTask 中的创建与接受参数在本文件内；把 REJECT 改成 ACCEPT 会改变关闭结果。
    @Test void rejectionRestoresExecutionAndAllowsAnotherRequest() {
        long id = executingTask();
        var before = fixture.service.detail(员工, id);
        fixture.service.terminate(员工, id);
        var rejected = fixture.service.review(队长, id, ReviewDecision.REJECT);
        assertEquals(before, fixture.service.detail(员工, id));
        assertNull(rejected.completedTime());
        assertEquals(0, fixture.service.completionRate(null).completed());
        assertEquals(1, fixture.service.completionRate(null).executable());
        assertEquals(TaskStatus.TO_BE_CLOSED, fixture.service.terminate(员工, id).status());
    }

    // 修改输入：先改 executingTask 的任务与关联人，再改 terminate、editRequest、resubmit 的 editRequest、replaceAssignees 和 disable 的参数。
    // 四个动作分别验证重复申请、编辑、重提和删除；改状态或参数后同步调整对应 STATE_CONFLICT 断言。
    @Test void pendingClosureRejectsMutationDeletionAndDuplicateRequest() {
        long id = executingTask();
        var pending = fixture.service.terminate(员工, id);
        conflict(() -> fixture.service.terminate(员工, id));
        conflict(() -> fixture.service.edit(员工, id, editRequest("改审批内容", at(2), at(6))));
        conflict(() -> fixture.service.resubmit(员工, id, editRequest("重提", at(2), at(6))));
        conflict(() -> fixture.service.replaceAssignees(员工, id, List.of()));
        conflict(() -> fixture.service.disable(员工, id));
        assertEquals(pending, fixture.service.detail(员工, id));
        assertFalse(fixture.repository.findByIdAndDisabledFalse(id).orElseThrow().isDisabled());
        assertEquals(TaskStatus.TO_BE_CLOSED, fixture.service.list(
                员工, List.of(TaskStatus.TO_BE_CLOSED), 0, 20).items().get(0).status());
    }

    @Test void closureRequiresCreatorAndIndependentStrictSuperior() {
        long id = executingTask();
        assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                () -> fixture.service.terminate(队长, id)).getCode());
        fixture.service.terminate(员工, id);
        for (var decision : ReviewDecision.values()) {
            assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                    () -> fixture.service.review(员工, id, decision)).getCode());
        }
        assertEquals(TaskStatus.TO_BE_CLOSED, fixture.service.detail(员工, id).status());
    }

    // 修改输入：改本方法 new long[]{管理员, 创始人} 的创建者编号，以及 createRequest("最高职位", at(1), at(5)) 的名称和起止。
    // 默认请求字段与 at 时间在 TaskFixture 中生成；换低层级创建者会改变直接关闭的前提。
    @Test void highestRoleCompletesWithoutReview() {
        for (long actor : new long[]{管理员, 创始人}) {
            long id = fixture.service.create(actor, createRequest("最高职位", at(1), at(5))).task().id();
            assertEquals(TaskStatus.CLOSED, fixture.service.terminate(actor, id).status());
            assertNotNull(fixture.service.detail(actor, id).completedTime());
            assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                    () -> fixture.service.review(actor, id, ReviewDecision.ACCEPT)).getCode());
        }
    }

    private void conflict(Runnable action) {
        assertEquals(ErrorCode.STATE_CONFLICT, assertThrows(ApiException.class, action::run).getCode());
    }
}
