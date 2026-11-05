package com.pandora.server.tests;

import com.pandora.server.repositories.TagRepository;
import com.pandora.server.requests.TagWrite;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.Tag;
import com.pandora.server.schema.TagTarget;
import com.pandora.server.schema.TargetType;
import com.pandora.server.services.BusinessException;
import com.pandora.server.services.PermissionEvaluator;
import com.pandora.server.services.TagService;
import com.pandora.server.services.TargetAccess;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.function.Executable;

import java.util.List;
import java.util.Map;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.any;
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
        Tag tag = mock(Tag.class);
        when(tag.getId()).thenReturn(9L);
        when(tag.getContent()).thenReturn("标签");
        when(tag.getColorTagHex()).thenReturn("#112233");
        when(repository.save(any(Tag.class))).thenReturn(tag);
        when(repository.lock(9)).thenReturn(Optional.of(tag));

        assertEquals("标签", service.create(founder, new TagWrite(" 标签 ", "#112233")).content());
        assertEquals("标签", service.edit(founder, 9, new TagWrite("标签", "#112233")).content());
        service.delete(founder, 9);

        verify(tag).edit("标签", "#112233");
        verify(tag).disable();
        verify(repository).disableRelations(9);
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
