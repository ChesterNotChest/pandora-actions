package com.pandora.server.tests.TaskTest;

import com.pandora.server.services.NotificationModule.NotificationOperations;

import com.pandora.server.tests.*;

import com.pandora.server.requests.TaskCreateRequest;

import com.pandora.server.requests.TaskDetailResponse;
import com.pandora.server.schema.TagTarget;
import com.pandora.server.schema.TargetType;
import com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder;
import com.pandora.server.services.ApiException;
import com.pandora.server.services.ErrorCode;
import com.pandora.server.services.TagTargetModule.TagProjection;
import com.pandora.server.services.TaskModule.TaskPermission;
import com.pandora.server.services.TaskService;
import org.junit.jupiter.api.Test;

import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;
import com.pandora.server.services.TaskModule.TaskOperations;
import com.pandora.server.services.TaskUserModule.TaskUserOperations;
import com.pandora.server.schema.Tag;

/**
 * 任务创建初始标签的服务层行为：只引用有效标签、去重保序、原子写入、
 * 空值不建关系，且不改变创建权限与任务状态。
 */
public class TaskInitialTagTest {

    @Test
    void createWithInitialTagsKeepsOrderAndExposesTags() {
        TaskFixture fixture = new TaskFixture();
        Tag a = fixture.tagRepository.addTag(101L, "初始A", "#AA0000");
        Tag b = fixture.tagRepository.addTag(102L, "初始B", "#00AA00");

        TaskDetailResponse created = fixture.service.create(
                TaskFixture.员工,
                TaskFixture.createRequestWithInitialTags(
                        "带初始标签的任务", List.of(102L, 101L, 102L))).task();

        assertNotNull(created.id());
        assertEquals(fixture.tagTargetRepository.relations().size(), 2);
        assertEquals(List.of(b.getId(), a.getId()),
                created.tags().stream().map(tag -> tag.tagId()).toList());
        assertEquals(List.of("初始B", "初始A"),
                created.tags().stream().map(tag -> tag.content()).toList());

        List<TagTarget> relations = fixture.tagTargetRepository.relations();
        assertEquals(List.of(102L, 101L), relations.stream().map(TagTarget::getTagId).toList());
        assertEquals(List.of(1L, 2L), relations.stream().map(TagTarget::getSelectionOrder).toList());
        assertTrue(relations.stream().allMatch(relation -> relation.getTargetType() == TargetType.TASK));
        assertTrue(relations.stream().allMatch(relation -> relation.getTargetId() == created.id()));
    }

    @Test
    void omittedOrEmptyInitialTagsWriteNoRelations() {
        TaskFixture fixture = new TaskFixture();

        TaskDetailResponse omitted = fixture.service.create(
                TaskFixture.员工,
                TaskFixture.createRequest("无标签", TaskFixture.at(1), TaskFixture.at(2))).task();
        TaskDetailResponse empty = fixture.service.create(
                TaskFixture.员工,
                TaskFixture.createRequestWithInitialTags("空标签", List.of())).task();

        assertTrue(omitted.tags().isEmpty());
        assertTrue(empty.tags().isEmpty());
        assertTrue(fixture.tagTargetRepository.relations().isEmpty());
    }

    @Test
    void unknownOrDisabledInitialTagFailsBeforeTaskWrite() {
        TaskFixture fixture = new TaskFixture();
        long before = fixture.repository.all().size();
        ApiException unknown = assertThrows(ApiException.class, () -> fixture.service.create(
                TaskFixture.员工,
                TaskFixture.createRequestWithInitialTags("未知标签", List.of(Long.MAX_VALUE))));
        assertEquals(ErrorCode.VALIDATION_FAILED, unknown.getCode());
        assertTrue(unknown.getFields().containsKey("initialTagIds"));
        assertEquals(before, fixture.repository.all().size());

        Tag disabled = fixture.tagRepository.addTag(103L, "停用标签", "#123456");
        fixture.tagRepository.disableTag(disabled.getId());
        ApiException inactive = assertThrows(ApiException.class, () -> fixture.service.create(
                TaskFixture.员工,
                TaskFixture.createRequestWithInitialTags("停用标签", List.of(disabled.getId()))));
        assertEquals(ErrorCode.VALIDATION_FAILED, inactive.getCode());
        assertTrue(inactive.getFields().containsKey("initialTagIds"));
        assertEquals(before, fixture.repository.all().size());
        assertTrue(fixture.tagTargetRepository.relations().isEmpty());
    }

    @Test
    void nonPositiveInitialTagFailsBeforeTaskWrite() {
        TaskFixture fixture = new TaskFixture();
        long before = fixture.repository.all().size();

        ApiException failure = assertThrows(ApiException.class, () -> fixture.service.create(
                TaskFixture.员工,
                TaskFixture.createRequestWithInitialTags("非法标签", List.of(0L))));

        assertEquals(ErrorCode.VALIDATION_FAILED, failure.getCode());
        assertTrue(failure.getFields().containsKey("initialTagIds"));
        assertEquals(before, fixture.repository.all().size());
        assertTrue(fixture.tagTargetRepository.relations().isEmpty());
    }

    @Test
    // 修改输入：改本方法 addTag 的 101L/标签值、when(denied.canCreate(...)) 的返回值和 createRequestWithInitialTags("越权创建", List.of(101L))。
    // 权限替身 denied 与任务服务装配在本方法内；共享请求默认值由 TaskFixture 生成。
    void initialTagsCannotBypassTaskCreatePermission() {
        TaskFixture fixture = new TaskFixture();
        fixture.tagRepository.addTag(101L, "可见标签", "#AA0000");
        TaskPermission denied = mock(TaskPermission.class);
        when(denied.canCreate(TaskFixture.员工)).thenReturn(false);
        TaskService deniedService = new TaskService(new com.pandora.server.services.TaskModule.TaskOperations(
                fixture.repository, denied, fixture.orgFacts, fixture.hierarchy, fixture.reviewers,
                (com.pandora.server.services.TaskUserModule.TaskUserOperations) org.springframework.test.util.ReflectionTestUtils.getField(fixture.taskUserService, "operations"), fixture.businessTime,
                new TagProjection(fixture.tagTargetRepository), fixture.tagRepository,
                fixture.tagTargetRepository,
                AdminAuditRecorder.NOOP,
                org.mockito.Mockito.mock(com.pandora.server.services.NotificationModule.NotificationOperations.class),
                TestTaskWriteLocks.with(fixture.repository)));
        long before = fixture.repository.all().size();

        ApiException failure = assertThrows(ApiException.class, () -> deniedService.create(
                TaskFixture.员工,
                TaskFixture.createRequestWithInitialTags("越权创建", List.of(101L))));

        assertEquals(ErrorCode.FORBIDDEN, failure.getCode());
        assertEquals(before, fixture.repository.all().size());
        assertTrue(fixture.tagTargetRepository.relations().isEmpty());
    }

    @Test
    void relationWriteFailureIsNotReportedAsSuccess() {
        TaskFixture fixture = new TaskFixture();
        fixture.tagRepository.addTag(101L, "失败标签", "#AA0000");
        fixture.tagTargetRepository.failNextRelationSave = true;

        assertThrows(IllegalStateException.class, () -> fixture.service.create(
                TaskFixture.员工,
                TaskFixture.createRequestWithInitialTags("关系写入失败", List.of(101L))));
        assertTrue(fixture.tagTargetRepository.relations().isEmpty());
    }
}
