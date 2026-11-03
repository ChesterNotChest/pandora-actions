package com.pandora.server.tests;

import com.pandora.server.requests.TagView;
import com.pandora.server.requests.TaskCreateRequest;
import com.pandora.server.requests.TaskDetailResponse;
import com.pandora.server.requests.TaskEditRequest;
import com.pandora.server.requests.TaskReviewRequest.ReviewDecision;
import com.pandora.server.requests.TaskSource;
import com.pandora.server.requests.TaskSubmissionResponse;
import com.pandora.server.schema.Tag;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.services.ApiException;
import com.pandora.server.services.ErrorCode;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.time.Instant;
import java.time.LocalDateTime;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.List;
import java.util.Set;

import static com.pandora.server.tests.TaskFixture.创始人;
import static com.pandora.server.tests.TaskFixture.员工;
import static com.pandora.server.tests.TaskFixture.管理员;
import static com.pandora.server.tests.TaskFixture.老总;
import static com.pandora.server.tests.TaskFixture.队长;
import static com.pandora.server.tests.TaskFixture.at;
import static com.pandora.server.tests.TaskFixture.createRequest;
import static com.pandora.server.tests.TaskFixture.createRequestWithInitialTags;
import static com.pandora.server.tests.TaskFixture.editRequest;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 任务生命周期、来源与写入合同的业务测试。
 *
 * <p>覆盖完整任务记录、关闭完成时间、审核通过/驳回保留内容与关联、重提保留原文、
 * 免审创建者的内容编辑、关联人换序重放、删除后编辑、派生截止时刻、派发来源与
 * 初始标签首色。
 */
class TaskLifecycleContractTest {

    private final TaskFixture fixture = new TaskFixture();

    @Test
    @DisplayName("一条任务被创建后，名称、创建者、起止、全天与状态都可读回")
    void taskRecordKeepsNameCreatorTimesAllDayAndStatus() {
        TaskDetailResponse detail = fixture.service.create(
                管理员,
                createRequest("完整记录",
                        LocalDateTime.of(2026, 10, 24, 14, 30),
                        LocalDateTime.of(2026, 10, 24, 15, 30),
                        true)).task();

        assertEquals("完整记录", detail.name());
        assertEquals("详情", detail.detail());
        assertEquals(管理员, detail.creatorId());
        assertEquals(Instant.parse("2026-10-23T16:00:00Z"), detail.startTime());
        assertEquals(Instant.parse("2026-10-24T15:59:59.999Z"), detail.endTime());
        assertTrue(detail.allDay());
        assertEquals(TaskStatus.IN_PROGRESS, detail.status());
        assertEquals(TaskSource.PERSONAL, detail.source());
    }

    @Test
    @DisplayName("关闭审核通过时完成时间取固定时钟的 UTC 瞬时，驳回不写完成时间")
    void closureApprovalRecordsFixedClockInstant() {
        long id = fixture.service.create(员工, createRequest("关闭完成", at(1), at(5))).task().id();
        fixture.service.review(队长, id, ReviewDecision.ACCEPT);

        assertNull(fixture.service.terminate(员工, id).completedTime());
        TaskDetailResponse closed = fixture.service.review(队长, id, ReviewDecision.ACCEPT);

        assertEquals(TaskStatus.CLOSED, closed.status());
        assertEquals(TaskFixture.FIXED_CLOCK.instant(), closed.completedTime());
    }

    @Test
    @DisplayName("上级接受待审核任务后，内容与任务-user 关联保持不变")
    void reviewAcceptPreservesContentAndRelations() {
        long id = fixture.service.create(员工,
                createRequest("审核通过", "原详情", at(1), at(5), List.of(队长))).task().id();
        TaskDetailResponse before = fixture.service.detail(员工, id);

        TaskDetailResponse after = fixture.service.review(队长, id, ReviewDecision.ACCEPT);

        assertEquals(before.name(), after.name());
        assertEquals(before.detail(), after.detail());
        assertEquals(before.assigneeIds(), after.assigneeIds());
        assertEquals(TaskStatus.IN_PROGRESS, after.status());
        assertNull(after.completedTime());
    }

    @Test
    @DisplayName("上级驳回待审核任务后，原文、关联与完成时间语义保持不变")
    void reviewRejectPreservesContentAndRelations() {
        long id = fixture.service.create(员工,
                createRequest("审核驳回", "原详情", at(1), at(5), List.of(队长))).task().id();
        TaskDetailResponse before = fixture.service.detail(员工, id);

        TaskDetailResponse after = fixture.service.review(队长, id, ReviewDecision.REJECT);

        assertEquals(before.name(), after.name());
        assertEquals(before.detail(), after.detail());
        assertEquals(before.assigneeIds(), after.assigneeIds());
        assertEquals(TaskStatus.REJECTED, after.status());
        assertNull(after.completedTime());
    }

    @Test
    @DisplayName("驳回后修改名称并重提：保留原详情、关联与同一任务标识")
    void resubmitPreservesOriginalDetailAndRelations() {
        long id = fixture.service.create(员工,
                createRequest("整改前", "原详情", at(1), at(5), List.of(队长))).task().id();
        fixture.service.review(队长, id, ReviewDecision.REJECT);

        TaskEditRequest request = new TaskEditRequest(
                "整改后", "原详情",
                at(2).atOffset(ZoneOffset.ofHours(8)),
                at(7).atOffset(ZoneOffset.ofHours(8)));
        TaskSubmissionResponse response = fixture.service.resubmit(员工, id, request);

        assertEquals(id, response.task().id());
        assertEquals("整改后", response.task().name());
        assertEquals("原详情", response.task().detail());
        assertEquals(List.of(队长), response.task().assigneeIds());
        assertEquals(TaskStatus.PENDING_REVIEW, response.task().status());
    }

    @Test
    @DisplayName("免审创建者的内容编辑保持进行中")
    void contentEditOnExemptCreatorStaysInProgress() {
        long id = fixture.service.create(
                创始人, createRequest("免审内容", at(1), at(5))).task().id();

        TaskSubmissionResponse after = fixture.service.edit(
                创始人, id, editRequest("免审改名", at(2), at(6)));

        assertEquals(TaskStatus.IN_PROGRESS, after.task().status());
        assertEquals("免审改名", after.task().name());
    }

    @Test
    @DisplayName("关联人换序与重复重放不触发重新判定")
    void assigneeReorderAndDuplicateReplayDoesNotRejudge() {
        long id = fixture.service.create(
                老总, createRequest("关联重放", at(1), at(5))).task().id();
        fixture.service.review(管理员, id, ReviewDecision.ACCEPT);

        var changed = fixture.service.replaceAssignees(老总, id, List.of(员工, 队长));
        assertEquals(TaskStatus.PENDING_REVIEW, changed.status(), "实际变化仍需重审");
        fixture.service.review(管理员, id, ReviewDecision.ACCEPT);

        var replay = fixture.service.replaceAssignees(老总, id, List.of(队长, 员工, 队长));

        assertEquals(TaskStatus.IN_PROGRESS, replay.status(),
                "同一集合换序或重复提交不是实际变化");
        assertEquals(Set.of(员工, 队长), Set.copyOf(replay.assigneeIds()));
    }

    @Test
    @DisplayName("任务被逻辑删除后，内容编辑按锁内当前状态返回不存在")
    void contentEditAfterDeletionReturnsNotFound() {
        long id = fixture.service.create(
                管理员, createRequest("删除后编辑", at(1), at(5))).task().id();
        fixture.service.disable(管理员, id);

        ApiException failure = assertThrows(ApiException.class,
                () -> fixture.service.edit(管理员, id, editRequest("改名", at(2), at(6))));

        assertEquals(ErrorCode.NOT_FOUND, failure.getCode());
    }

    @Test
    @DisplayName("创建与编辑全天任务时派生截止按业务日末物化，普通任务等于原始截止")
    void derivedDeadlineIsMaterializedForCreateAndEdit() {
        long allDayId = fixture.service.create(管理员,
                createRequest("全天排序键",
                        LocalDateTime.of(2026, 10, 5, 8, 0),
                        LocalDateTime.of(2026, 10, 5, 9, 0), true)).task().id();
        Task created = fixture.repository.findByIdAndDisabledFalse(allDayId).orElseThrow();
        assertEquals(Instant.parse("2026-10-05T15:59:59.999Z"), created.getEffectiveEndTime());

        fixture.service.edit(管理员, allDayId,
                editRequest("全天改日",
                        LocalDateTime.of(2026, 10, 6, 0, 0),
                        LocalDateTime.of(2026, 10, 6, 23, 59, 59, 999_000_000), true));
        Task edited = fixture.repository.findByIdAndDisabledFalse(allDayId).orElseThrow();
        assertEquals(Instant.parse("2026-10-06T15:59:59.999Z"), edited.getEffectiveEndTime());

        long normalId = fixture.service.create(管理员,
                createRequest("普通排序键", at(1), at(5))).task().id();
        Task normal = fixture.repository.findByIdAndDisabledFalse(normalId).orElseThrow();
        assertEquals(normal.getEndTime(), normal.getEffectiveEndTime());
    }

    @Test
    @DisplayName("员工创建的任务，关联上级能看到真实待审核状态，创建者看到个人来源")
    void employeeCreationIsVisibleToAssigneeWithTrueStatus() {
        long id = fixture.service.create(员工,
                createRequest("员工创建", at(1), at(5), List.of(队长))).task().id();

        TaskDetailResponse asAssignee = fixture.service.detail(队长, id);
        assertEquals(TaskStatus.PENDING_REVIEW, asAssignee.status());
        assertEquals(TaskSource.COMPANY, asAssignee.source());
        assertEquals(List.of(队长), asAssignee.assigneeIds());

        assertEquals(TaskSource.PERSONAL, fixture.service.detail(员工, id).source());
    }

    @Test
    @DisplayName("上级向下级派发后，下级看到公司来源与真实待审核状态，上级看到个人来源")
    void superiorDispatchBecomesCompanyTaskForSubordinate() {
        long id = fixture.service.create(队长,
                createRequest("上级派发", at(1), at(5), List.of(员工))).task().id();

        TaskDetailResponse asSubordinate = fixture.service.detail(员工, id);
        assertEquals(TaskStatus.PENDING_REVIEW, asSubordinate.status());
        assertEquals(TaskSource.COMPANY, asSubordinate.source());
        assertEquals(List.of(员工), asSubordinate.assigneeIds());

        assertEquals(TaskSource.PERSONAL, fixture.service.detail(队长, id).source());
    }

    @Test
    @DisplayName("全天任务在创建与重提入口也拒绝超过毫秒精度")
    void allDayMicroPrecisionRejectedOnCreateAndResubmit() {
        OffsetDateTime startMicros = OffsetDateTime.of(
                2026, 10, 24, 14, 30, 0, 123_456_000, ZoneOffset.ofHours(8));
        OffsetDateTime end = OffsetDateTime.of(
                2026, 10, 24, 15, 30, 0, 0, ZoneOffset.ofHours(8));

        TaskCreateRequest create = new TaskCreateRequest(
                "全天微秒", "详情", startMicros, end, null, true, null);
        ApiException createFailure = assertThrows(ApiException.class,
                () -> fixture.service.create(管理员, create));
        assertEquals(ErrorCode.VALIDATION_FAILED, createFailure.getCode());
        assertTrue(createFailure.getFields().containsKey("startTime"));
        assertEquals(0, fixture.repository.all().size());

        long id = fixture.service.create(
                员工, createRequest("全天重提", at(1), at(2), true)).task().id();
        fixture.service.review(队长, id, ReviewDecision.REJECT);
        TaskEditRequest resubmit = new TaskEditRequest(
                "重提微秒", "详情", startMicros, end, true);

        ApiException resubmitFailure = assertThrows(ApiException.class,
                () -> fixture.service.resubmit(员工, id, resubmit));

        assertEquals(ErrorCode.VALIDATION_FAILED, resubmitFailure.getCode());
        assertTrue(resubmitFailure.getFields().containsKey("startTime"));
        assertEquals(TaskStatus.REJECTED, fixture.service.detail(员工, id).status());
    }

    @Test
    @DisplayName("初始标签保序，首个标签的颜色作为任务首标签颜色")
    void initialTagOrderDeterminesFirstTagColor() {
        Tag a = fixture.tagRepository.addTag(101L, "初始A", "#AA0000");
        Tag b = fixture.tagRepository.addTag(102L, "初始B", "#00AA00");

        TaskDetailResponse created = fixture.service.create(员工,
                createRequestWithInitialTags("标签首色", List.of(102L, 101L))).task();

        assertNotNull(created.id());
        assertEquals(List.of(b.getId(), a.getId()),
                created.tags().stream().map(TagView::tagId).toList());
        assertEquals("#00AA00", created.tags().get(0).colorTagHex());
    }
}
