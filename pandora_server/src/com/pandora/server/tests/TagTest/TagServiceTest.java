package com.pandora.server.tests.TagTest;
import com.pandora.server.tests.TagTargetTest.FakeTagTargetRepository;
import static org.mockito.ArgumentMatchers.anyInt;
import com.pandora.server.tests.TaskTest.TaskFixture;
import com.pandora.server.tests.TaskTest.TestTaskWriteLocks;
import com.pandora.server.tests.shared.OrganizationFixtures;

import com.pandora.server.repositories.JournalRepository.JournalRepository;
import com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder;
import com.pandora.server.services.AdminAuditLogModule.AuditEvent;

import com.pandora.server.services.UserModule.UserFactsPort;
import com.pandora.server.repositories.RolePermissionRepository.RolePermissionRepository;
import com.pandora.server.repositories.TagRepository.TagRepository;
import com.pandora.server.repositories.TagTargetRepository.TagTargetRepository;
import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.requests.TagView;
import com.pandora.server.requests.TagWrite;
import com.pandora.server.schema.Journal;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.TagTarget;
import com.pandora.server.schema.TargetType;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.schema.TaskUser;
import com.pandora.server.services.shared.BusinessDate;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.JournalModule.JournalAccess;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.TagService;
import com.pandora.server.services.TagTargetModule.TargetAccess;
import com.pandora.server.services.NotificationModule.NotificationOperations;
import com.pandora.server.services.TaskModule.TaskPermission;
import com.pandora.server.services.TaskModule.TaskReviewReopener;
import jakarta.persistence.EntityManager;
import jakarta.persistence.TypedQuery;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.function.Executable;

import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.stream.Stream;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;
import com.pandora.server.requests.PersonalTopTasksRequest;
import com.pandora.server.requests.TaskReviewRequest;
import com.pandora.server.schema.Tag;

/** 标签定义的增删改只放行创始人；目标标记仍按目标权限放行。 */
public class TagServiceTest {

    private final TagRepository repository = mock(TagRepository.class);
    private final TagTargetRepository tagTargets = mock(TagTargetRepository.class);
    private final TargetAccess targets = mock(TargetAccess.class);
    private final TagService service = new TagService(repository, tagTargets, targets);

    private static PermissionEvaluator.UserFact actor(long id, Role role) {
        return new PermissionEvaluator.UserFact(id, role);
    }

    private static int status(Executable action) {
        return assertThrows(BusinessException.class, action).status();
    }

    @Test
    void commentAndTagRejectLiaisonTarget() {
        var employee = actor(7, Role.EMPLOYEE);
        assertEquals(400, status(() -> service.mark(employee, TargetType.CUSTOMER_LIAISON,
                5, 1, true)));
        verifyNoInteractions(tagTargets);
    }

    @Test
    void reorderPersistsAndValidates() {
        var revisions = mock(com.pandora.server.services.shared.ConditionalReadRevisions.class);
        org.springframework.test.util.ReflectionTestUtils.setField(service, "revisions", revisions);
        var owner = actor(1, Role.EMPLOYEE);
        for (var type : TargetType.values()) {
            var first = new TagTarget(12, type, 5, 1);
            var second = new TagTarget(18, type, 5, 2);
            var removed = new TagTarget(20, type, 5, 3);
            removed.disable();
            when(tagTargets.lockRelations(type, 5)).thenReturn(List.of(first, second, removed));
            assertEquals(400, status(() -> service.reorder(owner, type, 5, List.of(12L, 12L))));
            assertEquals(409, status(() -> service.reorder(owner, type, 5, List.of(12L, 20L))));
            assertEquals(1, first.getSelectionOrder());

            var listed = List.of(new TagView(18L, "B", "#123456"), new TagView(12L, "A", "#234567"));
            when(tagTargets.forTargets(type, List.of(5L))).thenReturn(Map.of(5L, listed));
            assertEquals(listed, service.reorder(owner, type, 5, List.of(18L, 12L)));
            assertEquals(1, second.getSelectionOrder());
            assertEquals(2, first.getSelectionOrder());
            assertTrue(removed.isDisabled());
            assertEquals(3, removed.getSelectionOrder());
            assertEquals(listed, service.reorder(owner, type, 5, List.of(18L, 12L)));
        }
        verify(revisions).mark(com.pandora.server.services.shared.ConditionalReadRevisions.Scope.TASKS);
        org.mockito.Mockito.verifyNoMoreInteractions(revisions);
    }

    @Test
    void failedEditKeepsImmutableActualOldSnapshotAfterEntityMutation() {
        var audit = mock(com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder.class);
        var audited = new TagService(repository, tagTargets, targets, audit, null);
        var tag = new Tag("old", "#123456");
        when(repository.lock(9)).thenReturn(Optional.of(tag));
        org.mockito.Mockito.doThrow(new org.springframework.dao.DataIntegrityViolationException("duplicate"))
                .when(repository).flush();
        assertThrows(org.springframework.dao.DataIntegrityViolationException.class,
                () -> audited.edit(actor(1, Role.FOUNDER), 9, new TagWrite("other", "#654321")));
        var event = org.mockito.ArgumentCaptor.forClass(com.pandora.server.services.AdminAuditLogModule.AuditEvent.class);
        verify(audit).failure(event.capture(), any(RuntimeException.class));
        assertEquals("old", event.getValue().before().values().get("name"));
        assertEquals("#123456", event.getValue().before().values().get("colorTagHex"));
        assertEquals("other", tag.getContent()); // The captured value must survive managed entity mutation.
    }

    @Test
    void unauthorizedEditDoesNotReadTargetOrAuditAttemptedValues() {
        var audit = mock(com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder.class);
        var audited = new TagService(repository, tagTargets, targets, audit, null);
        assertEquals(403, status(() -> audited.edit(actor(7, Role.EMPLOYEE), 9,
                new TagWrite("attempt", "#654321"))));
        verifyNoInteractions(repository);
        var event = org.mockito.ArgumentCaptor.forClass(com.pandora.server.services.AdminAuditLogModule.AuditEvent.class);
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
        verify(tagTargets).disableRelations(9);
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
                new com.pandora.server.repositories.JournalRepository.JournalRepository(entityManager), mock(TaskRepository.class), mock(TaskPermission.class),
                journalAccess, users, mock(BusinessDate.class),
                TestTaskWriteLocks.with(mock(TaskRepository.class)));
        TagService subject = new TagService(repository, tagTargets, realTargets);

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
                new com.pandora.server.repositories.JournalRepository.JournalRepository(entityManager), mock(TaskRepository.class), mock(TaskPermission.class),
                journalAccess, users, mock(BusinessDate.class),
                TestTaskWriteLocks.with(mock(TaskRepository.class)));
        TagService subject = new TagService(repository, tagTargets, realTargets);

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
        FakeTagTargetRepository tagTargets = new FakeTagTargetRepository(tags);
        Tag tag = tags.addTag(9L, "既有标签", "#123456");
        tagTargets.save(new TagTarget(9L, TargetType.TASK, 3L, 1));
        TargetAccess deniedTargets = mock(TargetAccess.class);
        var employee = actor(7L, Role.EMPLOYEE);
        doThrow(BusinessException.conflict())
                .when(deniedTargets).require(employee, TargetType.TASK, 3L, true, true);
        TagService subject = new TagService(tags, tagTargets, deniedTargets);

        BusinessException failure = assertThrows(BusinessException.class,
                () -> subject.mark(employee, TargetType.TASK, 3L, 9L, true));

        assertEquals("STATE_CONFLICT", failure.code());
        assertEquals(1, tagTargets.relations().size());
        assertFalse(tagTargets.relations().get(0).isDisabled());
        assertEquals(List.of(TagView.of(tag)), tagTargets.forTargets(TargetType.TASK, List.of(3L)).get(3L));
    }

    @Test
    @DisplayName("任务标签只允许当前负责人维护，已完成任务拒绝且不改关系")
    void taskTagMaintenanceUsesCurrentResponsibleAndFreezesCompleted() {
        TaskFixture fixture = new TaskFixture();
        FakeTagRepository taskTags = new FakeTagRepository();
        FakeTagTargetRepository taskTagTargets = new FakeTagTargetRepository(taskTags);
        Tag tag = taskTags.addTag(9L, "责任标签", "#123456");
        TargetAccess realTargets = new TargetAccess(
                new com.pandora.server.repositories.JournalRepository.JournalRepository(mock(EntityManager.class)), fixture.repository, fixture.taskPermission,
                mock(JournalAccess.class), mock(UserFactsPort.class), mock(BusinessDate.class),
                TestTaskWriteLocks.with(fixture.repository));
        TagService subject = new TagService(taskTags, taskTagTargets, realTargets,
                com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder.NOOP, null);

        long taskId = fixture.service.create(TaskFixture.员工,
                TaskFixture.createRequest("标签责任", TaskFixture.at(1), TaskFixture.at(5))).task().id();

        assertEquals("FORBIDDEN", assertThrows(BusinessException.class, () ->
                subject.mark(actor(TaskFixture.队长, Role.TEAM_LEAD), TargetType.TASK,
                        taskId, 9L, true)).code());
        assertTrue(taskTagTargets.relations().isEmpty(), "非负责人不得写标签关系");

        subject.mark(actor(TaskFixture.员工, Role.EMPLOYEE), TargetType.TASK, taskId, 9L, true);
        assertEquals(1, taskTagTargets.relations().size());

        fixture.service.review(TaskFixture.队长, taskId, com.pandora.server.requests.TaskReviewRequest.ReviewDecision.ACCEPT);
        fixture.service.terminate(TaskFixture.员工, taskId);
        assertEquals("STATE_CONFLICT", assertThrows(BusinessException.class, () ->
                subject.mark(actor(TaskFixture.员工, Role.EMPLOYEE), TargetType.TASK,
                        taskId, 9L, false)).code());
        assertEquals(1, taskTagTargets.relations().size(), "待验收不得变更标签");
        assertFalse(taskTagTargets.relations().get(0).isDisabled());
        fixture.service.review(TaskFixture.队长, taskId, com.pandora.server.requests.TaskReviewRequest.ReviewDecision.ACCEPT);
        assertEquals("STATE_CONFLICT", assertThrows(BusinessException.class, () ->
                subject.mark(actor(TaskFixture.员工, Role.EMPLOYEE), TargetType.TASK,
                        taskId, 9L, false)).code());
        assertEquals(1, taskTagTargets.relations().size(), "冻结任务不得删除既有标签关系");
        assertFalse(taskTagTargets.relations().get(0).isDisabled());
    }

    @Test
    @DisplayName("非创始人员工仍可给有编辑权限的目标选择标签")
    void nonFounderCanStillMarkTargets() {
        var employee = actor(7, Role.EMPLOYEE);
        Tag tag = mock(Tag.class);
        when(repository.lock(9)).thenReturn(Optional.of(tag));
        when(tagTargets.lockRelations(TargetType.TASK, 3)).thenReturn(List.of());
        when(tagTargets.forTargets(TargetType.TASK, List.of(3L))).thenReturn(Map.of());

        service.mark(employee, TargetType.TASK, 3, 9, true);

        verify(targets).require(employee, TargetType.TASK, 3, true, true);
        verify(tagTargets).save(any(TagTarget.class));
        verify(repository, never()).save(any(Tag.class));
    }

    @Test
    @DisplayName("任务普通关联人且历史创建人只能查看标签，add/remove 均拒绝且任务/关联不变")
    void taskTagViewOnlyAssociationCannotMarkTags() {
        TaskFixture fixture = new TaskFixture();
        FakeTagRepository tags = new FakeTagRepository();
        FakeTagTargetRepository tagTargets = new FakeTagTargetRepository(tags);
        Tag existing = tags.addTag(9L, "可读标签", "#123456");
        Tag other = tags.addTag(10L, "不可写标签", "#654321");
        Task task = fixture.repository.seed(900L, TaskFixture.员工, TaskStatus.IN_PROGRESS,
                instantAt(1), instantAt(5), instantAt(1), null, 10, TaskFixture.队长);
        fixture.taskUsers.seed(task.getId(), TaskFixture.员工, 1);
        tagTargets.save(new TagTarget(9L, TargetType.TASK, task.getId(), 1));

        TargetAccess realTargets = new TargetAccess(
                new com.pandora.server.repositories.JournalRepository.JournalRepository(mock(EntityManager.class)), fixture.repository, fixture.taskPermission,
                mock(JournalAccess.class), mock(UserFactsPort.class), mock(BusinessDate.class),
                TestTaskWriteLocks.with(fixture.repository));
        TagService subject = new TagService(tags, tagTargets, realTargets,
                com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder.NOOP, null);
        var reader = actor(TaskFixture.员工, Role.EMPLOYEE);
        TaskFacts taskBefore = TaskFacts.of(task);
        assertEquals(TaskFixture.员工, taskBefore.creatorId(), "历史创建人是普通关联人");
        assertEquals(TaskFixture.队长, taskBefore.responsibleUserId(), "历史创建人不是当前负责人");
        List<RelationRow> relationsBefore = relationRows(
                fixture.taskUsers.findByTaskIdOrderByIdAsc(task.getId()));
        List<TagRelationFact> tagsBefore = tagRelationFacts(tagTargets.relations());

        assertEquals(List.of(TagView.of(existing)),
                subject.selected(reader, TargetType.TASK, task.getId()));
        assertFalse(subject.editable(reader, TargetType.TASK, task.getId()));
        assertEquals("FORBIDDEN", assertThrows(BusinessException.class, () ->
                subject.mark(reader, TargetType.TASK, task.getId(), other.getId(), true)).code());
        assertEquals("FORBIDDEN", assertThrows(BusinessException.class, () ->
                subject.mark(reader, TargetType.TASK, task.getId(), existing.getId(), false)).code());

        Task after = fixture.repository.findById(task.getId()).orElseThrow();
        assertEquals(TaskStatus.IN_PROGRESS, after.getStatus());
        assertEquals(taskBefore, TaskFacts.of(after));
        assertSameRelationRows(relationsBefore, relationRows(
                fixture.taskUsers.findByTaskIdOrderByIdAsc(task.getId())));
        assertEquals(tagsBefore, tagRelationFacts(tagTargets.relations()));
        assertEquals(List.of(TagView.of(existing)),
                subject.selected(reader, TargetType.TASK, task.getId()));
    }

    @Test
    @DisplayName("今天日志只有查看资格：可读已有标签，add/remove FORBIDDEN，正文/关系不变")
    void todayJournalReadOnlyCanReadExistingTags() {
        Instant now = Instant.parse("2026-11-17T04:00:00Z");
        JournalTagContext context = journalContext(
                now.minus(Duration.ofHours(1)), false, now);
        var reader = actor(9L, Role.EMPLOYEE);

        assertEquals(List.of(TagView.of(context.existingTag())),
                context.service().selected(reader, TargetType.JOURNAL, context.journalId()));
        assertFalse(context.service().editable(reader, TargetType.JOURNAL, context.journalId()));
        assertEquals("FORBIDDEN", assertThrows(BusinessException.class, () ->
                context.service().mark(reader, TargetType.JOURNAL, context.journalId(), 10L, true)).code());
        assertEquals("FORBIDDEN", assertThrows(BusinessException.class, () ->
                context.service().mark(reader, TargetType.JOURNAL, context.journalId(), 9L, false)).code());

        assertEquals("原文", context.journal().getContent());
        assertEquals(List.of(TagView.of(context.existingTag())),
                context.service().selected(reader, TargetType.JOURNAL, context.journalId()));
        assertEquals(List.of(new TagRelationFact(9L, context.journalId(), TargetType.JOURNAL, 1, false)),
                tagRelationFacts(context.targets().relations()));
    }

    @Test
    @DisplayName("超过 24 小时日志标签写 STATE_CONFLICT；已有标签仍可读，正文/关系不变")
    void expiredJournalTagWriteConflictsAndKeepsReadableTags() {
        Instant now = Instant.parse("2026-11-17T04:00:00Z");
        JournalTagContext context = journalContext(
                now.minus(Duration.ofHours(25)), true, now);
        var reader = actor(9L, Role.EMPLOYEE);

        assertEquals(List.of(TagView.of(context.existingTag())),
                context.service().selected(reader, TargetType.JOURNAL, context.journalId()));
        assertFalse(context.service().editable(reader, TargetType.JOURNAL, context.journalId()));
        assertEquals("STATE_CONFLICT", assertThrows(BusinessException.class, () ->
                context.service().mark(reader, TargetType.JOURNAL, context.journalId(), 10L, true)).code());
        assertEquals("STATE_CONFLICT", assertThrows(BusinessException.class, () ->
                context.service().mark(reader, TargetType.JOURNAL, context.journalId(), 9L, false)).code());

        assertEquals("原文", context.journal().getContent());
        assertEquals(List.of(TagView.of(context.existingTag())),
                context.service().selected(reader, TargetType.JOURNAL, context.journalId()));
        assertEquals(List.of(new TagRelationFact(9L, context.journalId(), TargetType.JOURNAL, 1, false)),
                tagRelationFacts(context.targets().relations()));
    }

    @Test
    @DisplayName("任务标签实际变化按当前 owner/审核人重判；内容/关联不变，原样重放不重判")
    void taskTagEditingUsesResponsibleAndReviewer() {
        TaskFixture fixture = new TaskFixture();
        FakeTagRepository tags = new FakeTagRepository();
        FakeTagTargetRepository tagTargets = new FakeTagTargetRepository(tags);
        Tag tag = tags.addTag(9L, "重判标签", "#123456");
        NotificationOperations notifications = mock(NotificationOperations.class);
        TagService subject = taskTagService(fixture, tags, tagTargets, notifications);

        long taskId = fixture.service.create(TaskFixture.员工,
                TaskFixture.createRequest("标签重判", TaskFixture.at(1), TaskFixture.at(5),
                        List.of(TaskFixture.队长))).task().id();
        fixture.service.review(TaskFixture.队长, taskId,
                com.pandora.server.requests.TaskReviewRequest.ReviewDecision.ACCEPT);
        fixture.taskUserService.replacePersonalTop(TaskFixture.队长,
                List.of(new com.pandora.server.requests.PersonalTopTasksRequest.Entry(taskId, 2)));

        Task beforeTask = fixture.repository.findById(taskId).orElseThrow();
        TaskFacts beforeFacts = TaskFacts.of(beforeTask);
        List<RelationRow> beforeRelations = relationRows(
                fixture.taskUsers.findByTaskIdOrderByIdAsc(taskId));
        assertEquals(TaskStatus.IN_PROGRESS, beforeTask.getStatus());
        assertEquals(TaskFixture.队长,
                fixture.taskPermission.currentReviewer(beforeTask).orElseThrow(),
                "非自审当前审核人由当前组织事实解析");

        assertEquals(List.of(TagView.of(tag)), subject.mark(
                actor(TaskFixture.员工, Role.EMPLOYEE), TargetType.TASK, taskId, 9L, true));
        Task afterActualChange = fixture.repository.findById(taskId).orElseThrow();
        assertEquals(TaskStatus.PENDING_REVIEW, afterActualChange.getStatus(),
                "操作者不是当前审核人，实际变化进入待审核");
        assertEquals(beforeFacts, TaskFacts.of(afterActualChange));
        assertSameRelationRows(beforeRelations, relationRows(
                fixture.taskUsers.findByTaskIdOrderByIdAsc(taskId)));
        assertEquals(1, tagRelationsFor(tagTargets, taskId).size());

        subject.mark(actor(TaskFixture.员工, Role.EMPLOYEE), TargetType.TASK, taskId, 9L, true);
        assertEquals(TaskStatus.PENDING_REVIEW,
                fixture.repository.findById(taskId).orElseThrow().getStatus(), "原样重放不重判");
        assertSameRelationRows(beforeRelations, relationRows(
                fixture.taskUsers.findByTaskIdOrderByIdAsc(taskId)));
        assertEquals(1, tagRelationsFor(tagTargets, taskId).size(), "重放不新增标签关系");

        long selfTaskId = fixture.service.create(TaskFixture.创始人,
                TaskFixture.createRequest("自审标签", TaskFixture.at(1), TaskFixture.at(5),
                        List.of(TaskFixture.员工), 10)).task().id();
        fixture.taskUserService.replacePersonalTop(TaskFixture.员工,
                List.of(new com.pandora.server.requests.PersonalTopTasksRequest.Entry(selfTaskId, 1)));
        Task selfBefore = fixture.repository.findById(selfTaskId).orElseThrow();
        TaskFacts selfFacts = TaskFacts.of(selfBefore);
        List<RelationRow> selfRelations = relationRows(
                fixture.taskUsers.findByTaskIdOrderByIdAsc(selfTaskId));
        assertEquals(TaskStatus.IN_PROGRESS, selfBefore.getStatus());
        assertEquals(TaskFixture.创始人,
                fixture.taskPermission.currentReviewer(selfBefore).orElseThrow(),
                "自审任务的当前审核人就是负责人");

        subject.mark(actor(TaskFixture.创始人, Role.FOUNDER), TargetType.TASK, selfTaskId, 9L, true);
        Task selfAfter = fixture.repository.findById(selfTaskId).orElseThrow();
        assertEquals(TaskStatus.IN_PROGRESS, selfAfter.getStatus(),
                "负责人就是当前审核人，实际变化即时通过");
        assertEquals(selfFacts, TaskFacts.of(selfAfter));
        assertSameRelationRows(selfRelations, relationRows(
                fixture.taskUsers.findByTaskIdOrderByIdAsc(selfTaskId)));

        Task historical = fixture.repository.seed(950L, TaskFixture.员工, TaskStatus.PENDING_REVIEW,
                instantAt(1), instantAt(5), instantAt(1), null, 10, TaskFixture.创始人);
        fixture.taskUsers.seed(historical.getId(), TaskFixture.员工, 1);
        tagTargets.save(new TagTarget(9L, TargetType.TASK, historical.getId(), 1));
        TaskFacts historicalFacts = TaskFacts.of(historical);
        List<RelationRow> historicalRelations = relationRows(
                fixture.taskUsers.findByTaskIdOrderByIdAsc(historical.getId()));
        assertEquals(TaskFixture.创始人,
                fixture.taskPermission.currentReviewer(historical).orElseThrow(),
                "历史 pending 任务的当前审核人仍是现负责人");

        subject.mark(actor(TaskFixture.创始人, Role.FOUNDER), TargetType.TASK,
                historical.getId(), 9L, true);
        Task historicalAfter = fixture.repository.findById(historical.getId()).orElseThrow();
        assertEquals(TaskStatus.PENDING_REVIEW, historicalAfter.getStatus(),
                "原样重放不得把待审核任务重判为通过");
        assertEquals(historicalFacts, TaskFacts.of(historicalAfter));
        assertSameRelationRows(historicalRelations, relationRows(
                fixture.taskUsers.findByTaskIdOrderByIdAsc(historical.getId())));
        assertEquals(1, tagRelationsFor(tagTargets, historical.getId()).size());
    }

    private record RelationRow(Long id, Long taskId, Long userId, Integer displayOrder,
                               boolean disabled) {
    }

    private record TagRelationFact(long tagId, long targetId, TargetType type, long order,
                                   boolean disabled) {
    }

    private record TaskFacts(String name, String detail, Long creatorId, Integer departmentId,
                             Long responsibleUserId, Instant startTime, Instant endTime,
                             boolean allDay, Instant createdTime, Instant completedTime) {
        private static TaskFacts of(Task task) {
            return new TaskFacts(task.getName(), task.getDetail(), task.getCreatorId(),
                    task.getDepartmentId(), task.getResponsibleUserId(), task.getStartTime(),
                    task.getEndTime(), task.isAllDay(), task.getCreatedTime(),
                    task.getCompletedTime());
        }
    }

    private static List<RelationRow> relationRows(List<TaskUser> rows) {
        return rows.stream()
                .map(row -> new RelationRow(row.getId(), row.getTaskId(), row.getUserId(),
                        row.getDisplayOrder(), row.isDisabled()))
                .toList();
    }

    private static List<TagRelationFact> tagRelationFacts(List<TagTarget> rows) {
        return rows.stream()
                .map(row -> new TagRelationFact(row.getTagId(), row.getTargetId(),
                        row.getTargetType(), row.getSelectionOrder(), row.isDisabled()))
                .toList();
    }

    private static List<TagTarget> tagRelationsFor(FakeTagTargetRepository tags, long taskId) {
        return tags.relations().stream()
                .filter(row -> row.getTargetType() == TargetType.TASK)
                .filter(row -> row.getTargetId() == taskId)
                .toList();
    }

    private static void assertSameRelationRows(List<RelationRow> expected,
                                               List<RelationRow> actual) {
        assertEquals(expected, actual, "普通关联行全字段不变");
    }

    private static TagService taskTagService(TaskFixture fixture, FakeTagRepository tags,
                                             FakeTagTargetRepository tagTargets,
                                             NotificationOperations notifications) {
        TargetAccess realTargets = new TargetAccess(
                new com.pandora.server.repositories.JournalRepository.JournalRepository(mock(EntityManager.class)), fixture.repository, fixture.taskPermission,
                mock(JournalAccess.class), mock(UserFactsPort.class), mock(BusinessDate.class),
                TestTaskWriteLocks.with(fixture.repository));
        TaskReviewReopener taskReview = new TaskReviewReopener(
                fixture.repository, fixture.taskPermission, notifications,
                TestTaskWriteLocks.with(fixture.repository));
        return new TagService(tags, tagTargets, realTargets,
                com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder.NOOP, taskReview);
    }

    private record JournalTagContext(TagService service, FakeTagRepository tags,
                                     FakeTagTargetRepository targets, Journal journal,
                                     long journalId, Tag existingTag) {
    }

    private static JournalTagContext journalContext(Instant createdAt, boolean editPermission,
                                                    Instant now) {
        long journalId = 7L;
        long ownerId = 9L;
        Journal journal = new Journal("原文", ownerId, LocalDate.of(2026, 11, 17), createdAt);
        org.springframework.test.util.ReflectionTestUtils.setField(journal, "id", journalId);
        EntityManager entityManager = mock(EntityManager.class);
        when(entityManager.find(Journal.class, journalId)).thenReturn(journal);
        TypedQuery<Journal> locked = mock(TypedQuery.class);
        when(locked.setParameter(anyString(), any())).thenReturn(locked);
        when(locked.setLockMode(any())).thenReturn(locked);
        when(locked.getResultStream()).thenAnswer(invocation -> Stream.of(journal));
        when(entityManager.createQuery(anyString(), eq(Journal.class))).thenReturn(locked);

        RolePermissionRepository permissionRows = mock(RolePermissionRepository.class);
        when(permissionRows.findActive(Role.EMPLOYEE, "view", "jrnl"))
                .thenReturn(Optional.of(OrganizationFixtures.config(Role.EMPLOYEE, "hie:view:jrnl")));
        if (editPermission) {
            when(permissionRows.findActive(Role.EMPLOYEE, "edit", "jrnl"))
                    .thenReturn(Optional.of(OrganizationFixtures.config(Role.EMPLOYEE, "hie:edit:jrnl")));
        }
        UserFactsPort users = mock(UserFactsPort.class);
        when(users.find(ownerId)).thenReturn(Optional.of(actor(ownerId, Role.EMPLOYEE)));
        when(users.isAncestorOrSelf(ownerId, ownerId)).thenReturn(true);
        JournalAccess journalAccess = new JournalAccess(
                new PermissionService(permissionRows, authorization -> 0L, users), users);
        BusinessDate dates = mock(BusinessDate.class);
        when(dates.now()).thenReturn(now);
        TargetAccess realTargets = new TargetAccess(
                new com.pandora.server.repositories.JournalRepository.JournalRepository(entityManager), mock(TaskRepository.class), mock(TaskPermission.class),
                journalAccess, users, dates,
                TestTaskWriteLocks.with(mock(TaskRepository.class)));

        FakeTagRepository tags = new FakeTagRepository();
        Tag existingTag = tags.addTag(9L, "既有标签", "#123456");
        tags.addTag(10L, "新标签", "#654321");
        FakeTagTargetRepository targets = new FakeTagTargetRepository(tags);
        targets.save(new TagTarget(9L, TargetType.JOURNAL, journalId, 1));
        TagService service = new TagService(tags, targets, realTargets,
                com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder.NOOP, null);
        return new JournalTagContext(service, tags, targets, journal, journalId, existingTag);
    }

    private static Instant instantAt(int day) {
        return TaskFixture.at(day).toInstant(ZoneOffset.ofHours(8));
    }

    @Test
    @DisplayName("超大偏移且总数更大时不读取仓储且 last=true")
    void overflowingOffsetWithHugeTotalSkipsQuery() {
        when(repository.count()).thenReturn(4_000_000_000L);

        var result = service.page(30_000_000, 100);

        org.junit.jupiter.api.Assertions.assertTrue(result.items().isEmpty());
        org.junit.jupiter.api.Assertions.assertTrue(result.last());
        org.mockito.Mockito.verify(repository, org.mockito.Mockito.never()).page(anyInt(), anyInt());
    }

}
