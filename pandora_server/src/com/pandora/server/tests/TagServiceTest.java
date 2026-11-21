package com.pandora.server.tests;

import com.pandora.server.ports.UserFactsPort;
import com.pandora.server.repositories.RolePermissionRepository;
import com.pandora.server.repositories.TagRepository;
import com.pandora.server.repositories.TaskRepository;
import com.pandora.server.requests.TagView;
import com.pandora.server.requests.TagWrite;
import com.pandora.server.schema.Journal;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.Tag;
import com.pandora.server.schema.TagTarget;
import com.pandora.server.schema.TargetType;
import com.pandora.server.services.BusinessDate;
import com.pandora.server.services.BusinessException;
import com.pandora.server.services.JournalAccess;
import com.pandora.server.services.PermissionEvaluator;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.TagService;
import com.pandora.server.services.TargetAccess;
import com.pandora.server.services.TaskPermission;
import jakarta.persistence.EntityManager;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.function.Executable;

import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

/** 标签定义的增删改只放行创始人；目标标记仍按目标权限放行。 */
class TagServiceTest {

    private final TagRepository repository = mock(TagRepository.class);
    private final TargetAccess targets = mock(TargetAccess.class);
    private final TagService service = new TagService(repository, targets);

    private static PermissionEvaluator.UserFact actor(long id, Role role) {
        return new PermissionEvaluator.UserFact(id, role);
    }

    private static int status(Executable action) {
        return assertThrows(BusinessException.class, action).status();
    }

    @Test
    void failedEditKeepsImmutableActualOldSnapshotAfterEntityMutation() {
        var audit = mock(com.pandora.server.services.AdminAuditRecorder.class);
        var audited = new TagService(repository, targets, audit, null);
        var tag = new Tag("old", "#123456");
        when(repository.lock(9)).thenReturn(Optional.of(tag));
        org.mockito.Mockito.doThrow(new org.springframework.dao.DataIntegrityViolationException("duplicate"))
                .when(repository).flush();
        assertThrows(org.springframework.dao.DataIntegrityViolationException.class,
                () -> audited.edit(actor(1, Role.FOUNDER), 9, new TagWrite("other", "#654321")));
        var event = org.mockito.ArgumentCaptor.forClass(com.pandora.server.services.AuditEvent.class);
        verify(audit).failure(event.capture(), any(RuntimeException.class));
        assertEquals("old", event.getValue().before().values().get("name"));
        assertEquals("#123456", event.getValue().before().values().get("colorTagHex"));
        assertEquals("other", tag.getContent()); // The captured value must survive managed entity mutation.
    }

    @Test
    void unauthorizedEditDoesNotReadTargetOrAuditAttemptedValues() {
        var audit = mock(com.pandora.server.services.AdminAuditRecorder.class);
        var audited = new TagService(repository, targets, audit, null);
        assertEquals(403, status(() -> audited.edit(actor(7, Role.EMPLOYEE), 9,
                new TagWrite("attempt", "#654321"))));
        verifyNoInteractions(repository);
        var event = org.mockito.ArgumentCaptor.forClass(com.pandora.server.services.AuditEvent.class);
        verify(audit).failure(event.capture(), any(RuntimeException.class));
        assertEquals(Map.of(), event.getValue().before().values());
    }

    @Test
    @DisplayName("非创始人不能创建、编辑或删除标签定义")
    void onlyFounderManagesDefinitions() {
        for (Role role : Role.values()) {
            if (role == Role.FOUNDER) continue;
            var actor = actor(7, role);
            assertEquals(403, status(() -> service.create(actor, new TagWrite("标签", "#112233"))));
            assertEquals(403, status(() -> service.edit(actor, 9, new TagWrite("标签", "#112233"))));
            assertEquals(403, status(() -> service.delete(actor, 9)));
        }
        verifyNoInteractions(repository);
    }

    @Test
    @DisplayName("创始人可以创建、编辑和删除标签定义")
    void founderManagesDefinitions() {
        var founder = actor(1, Role.FOUNDER);
        Tag tag = new Tag("标签", "#112233");
        org.springframework.test.util.ReflectionTestUtils.setField(tag, "id", 9L);
        when(repository.save(any(Tag.class))).thenAnswer(invocation -> {
            Tag saved = invocation.getArgument(0);
            org.springframework.test.util.ReflectionTestUtils.setField(saved, "id", 9L);
            return saved;
        });
        when(repository.lock(9)).thenReturn(Optional.of(tag));

        assertEquals(new TagView(9, "标签", "#112233"),
                service.create(founder, new TagWrite(" 标签 ", "#112233")));
        verify(repository).save(any(Tag.class));

        assertEquals(new TagView(9, "新标签", "#445566"),
                service.edit(founder, 9, new TagWrite(" 新标签 ", "#445566")));
        assertEquals("新标签", tag.getContent());
        assertEquals("#445566", tag.getColorTagHex());
        verify(repository).flush();

        service.delete(founder, 9);
        assertTrue(tag.isDisabled());
        verify(repository).disableRelations(9);
    }

    @Test
    @DisplayName("读取已选标签：hie 下非本人且无下级时返回 403，且不查询标签关系")
    void selectedRejectsActorWithoutTargetViewPermission() {
        long journalId = 7L;
        long ownerId = 9L;
        EntityManager entityManager = mock(EntityManager.class);
        Journal journal = new Journal("原文", ownerId, LocalDate.of(2026, 11, 17));
        when(entityManager.find(Journal.class, journalId)).thenReturn(journal);

        RolePermissionRepository permissionRows = mock(RolePermissionRepository.class);
        when(permissionRows.findActive(Role.EMPLOYEE, "view", "jrnl"))
                .thenReturn(Optional.of(OrganizationFixtures.config(Role.EMPLOYEE, "hie:view:jrnl")));
        UserFactsPort users = mock(UserFactsPort.class);
        when(users.find(ownerId)).thenReturn(Optional.of(actor(ownerId, Role.EMPLOYEE)));
        when(users.subordinateIds(7L)).thenReturn(java.util.Set.of());
        JournalAccess journalAccess = new JournalAccess(
                new PermissionService(permissionRows, authorization -> 0L, users), users);
        TargetAccess realTargets = new TargetAccess(
                entityManager, mock(TaskRepository.class), mock(TaskPermission.class),
                journalAccess, users, mock(BusinessDate.class));
        TagService subject = new TagService(repository, realTargets);

        BusinessException failure = assertThrows(BusinessException.class,
                () -> subject.selected(actor(7L, Role.EMPLOYEE), TargetType.JOURNAL, journalId));

        assertEquals("FORBIDDEN", failure.code());
        assertEquals(403, failure.status());
        verifyNoInteractions(repository);
    }

    @Test
    @DisplayName("标签可编辑查询：无查看权返回 403 且不读取标签关系")
    void editableRejectsActorWithoutTargetViewPermission() {
        long journalId = 7L;
        long ownerId = 9L;
        EntityManager entityManager = mock(EntityManager.class);
        Journal journal = new Journal("原文", ownerId, LocalDate.of(2026, 11, 17));
        when(entityManager.find(Journal.class, journalId)).thenReturn(journal);

        RolePermissionRepository permissionRows = mock(RolePermissionRepository.class);
        when(permissionRows.findActive(Role.EMPLOYEE, "view", "jrnl"))
                .thenReturn(Optional.of(OrganizationFixtures.config(Role.EMPLOYEE, "hie:view:jrnl")));
        UserFactsPort users = mock(UserFactsPort.class);
        when(users.find(ownerId)).thenReturn(Optional.of(actor(ownerId, Role.EMPLOYEE)));
        when(users.subordinateIds(7L)).thenReturn(java.util.Set.of());
        JournalAccess journalAccess = new JournalAccess(
                new PermissionService(permissionRows, authorization -> 0L, users), users);
        TargetAccess realTargets = new TargetAccess(
                entityManager, mock(TaskRepository.class), mock(TaskPermission.class),
                journalAccess, users, mock(BusinessDate.class));
        TagService subject = new TagService(repository, realTargets);

        BusinessException failure = assertThrows(BusinessException.class,
                () -> subject.editable(actor(7L, Role.EMPLOYEE), TargetType.JOURNAL, journalId));

        assertEquals("FORBIDDEN", failure.code());
        assertEquals(403, failure.status());
        verifyNoInteractions(repository);
    }

    @Test
    @DisplayName("关闭任务标签写入被拒时既有关系保持不变")
    void closedTaskTagRejectionKeepsRelations() {
        FakeTagRepository tags = new FakeTagRepository();
        Tag tag = tags.addTag(9L, "既有标签", "#123456");
        tags.save(new TagTarget(9L, TargetType.TASK, 3L, 1));
        TargetAccess deniedTargets = mock(TargetAccess.class);
        var employee = actor(7L, Role.EMPLOYEE);
        doThrow(BusinessException.conflict())
                .when(deniedTargets).require(employee, TargetType.TASK, 3L, true, true);
        TagService subject = new TagService(tags, deniedTargets);

        BusinessException failure = assertThrows(BusinessException.class,
                () -> subject.mark(employee, TargetType.TASK, 3L, 9L, true));

        assertEquals("STATE_CONFLICT", failure.code());
        assertEquals(1, tags.relations().size());
        assertFalse(tags.relations().get(0).isDisabled());
        assertEquals(List.of(TagView.of(tag)), tags.forTargets(TargetType.TASK, List.of(3L)).get(3L));
    }

    @Test
    @DisplayName("任务标签只允许当前负责人维护，已完成任务拒绝且不改关系")
    void taskTagMaintenanceUsesCurrentResponsibleAndFreezesCompleted() {
        TaskFixture fixture = new TaskFixture();
        FakeTagRepository taskTags = new FakeTagRepository();
        Tag tag = taskTags.addTag(9L, "责任标签", "#123456");
        TargetAccess realTargets = new TargetAccess(
                mock(EntityManager.class), fixture.repository, fixture.taskPermission,
                mock(JournalAccess.class), mock(UserFactsPort.class), mock(BusinessDate.class));
        TagService subject = new TagService(taskTags, realTargets,
                com.pandora.server.services.AdminAuditRecorder.NOOP, null);

        long taskId = fixture.service.create(TaskFixture.员工,
                TaskFixture.createRequest("标签责任", TaskFixture.at(1), TaskFixture.at(5))).task().id();

        assertEquals("FORBIDDEN", assertThrows(BusinessException.class, () ->
                subject.mark(actor(TaskFixture.队长, Role.TEAM_LEAD), TargetType.TASK,
                        taskId, 9L, true)).code());
        assertTrue(taskTags.relations().isEmpty(), "非负责人不得写标签关系");

        subject.mark(actor(TaskFixture.员工, Role.EMPLOYEE), TargetType.TASK, taskId, 9L, true);
        assertEquals(1, taskTags.relations().size());

        fixture.service.review(TaskFixture.队长, taskId, com.pandora.server.requests.TaskReviewRequest.ReviewDecision.ACCEPT);
        fixture.service.terminate(TaskFixture.员工, taskId);
        fixture.service.review(TaskFixture.队长, taskId, com.pandora.server.requests.TaskReviewRequest.ReviewDecision.ACCEPT);
        assertEquals("STATE_CONFLICT", assertThrows(BusinessException.class, () ->
                subject.mark(actor(TaskFixture.员工, Role.EMPLOYEE), TargetType.TASK,
                        taskId, 9L, false)).code());
        assertEquals(1, taskTags.relations().size(), "冻结任务不得删除既有标签关系");
        assertFalse(taskTags.relations().get(0).isDisabled());
    }

    @Test
    @DisplayName("非创始人员工仍可给有编辑权限的目标选择标签")
    void nonFounderCanStillMarkTargets() {
        var employee = actor(7, Role.EMPLOYEE);
        Tag tag = mock(Tag.class);
        when(repository.lock(9)).thenReturn(Optional.of(tag));
        when(repository.lockRelations(TargetType.TASK, 3)).thenReturn(List.of());
        when(repository.forTargets(TargetType.TASK, List.of(3L))).thenReturn(Map.of());

        service.mark(employee, TargetType.TASK, 3, 9, true);

        verify(targets).require(employee, TargetType.TASK, 3, true, true);
        verify(repository).save(any(TagTarget.class));
        verify(repository, never()).save(any(Tag.class));
    }
}
