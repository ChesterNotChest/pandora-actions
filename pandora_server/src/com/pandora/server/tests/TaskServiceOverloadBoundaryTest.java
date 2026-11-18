package com.pandora.server.tests;

import com.pandora.server.requests.TaskReviewRequest.ReviewDecision;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.services.ApiException;
import com.pandora.server.services.ErrorCode;
import org.junit.jupiter.api.Test;

import java.util.List;

import static com.pandora.server.tests.TaskFixture.at;
import static com.pandora.server.tests.TaskFixture.atInstant;
import static com.pandora.server.tests.TaskFixture.createRequest;
import static org.junit.jupiter.api.Assertions.*;

/** TaskService 重载入口与组合参数的直接边界断言。 */
class TaskServiceOverloadBoundaryTest {

    private final TaskFixture fixture = new TaskFixture();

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

    @Test void replaceAssigneesAcceptsEmptySetBoundary() {
        long id = fixture.service.create(TaskFixture.员工,
                createRequest("清空关联", at(1), at(5))).task().id();
        fixture.service.replaceAssignees(TaskFixture.员工, id, List.of(TaskFixture.队长));

        var cleared = fixture.service.replaceAssignees(TaskFixture.员工, id, List.of());

        assertTrue(cleared.assigneeIds().isEmpty());
        assertTrue(fixture.taskUserService.listAssigneeIds(id).isEmpty());
    }

    @Test void detailRejectsInvalidIdentifiersAsNotFound() {
        for (long invalid : new long[]{0L, -1L}) {
            assertEquals(ErrorCode.NOT_FOUND, assertThrows(ApiException.class,
                    () -> fixture.service.detail(TaskFixture.员工, invalid)).getCode());
        }
    }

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

    @Test void mineOnlyOverloadRejectsAssociatedUserAndAssociatedOnlyTogether() {
        ApiException failure = assertThrows(ApiException.class, () -> fixture.service
                .list(TaskFixture.员工, null, null, null, null, true,
                        TaskFixture.员工, true, 0, 10));
        assertEquals(ErrorCode.VALIDATION_FAILED, failure.getCode());
        assertTrue(failure.getFields().containsKey("associatedUserId"));
        assertTrue(failure.getFields().containsKey("associatedOnly"));
    }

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
