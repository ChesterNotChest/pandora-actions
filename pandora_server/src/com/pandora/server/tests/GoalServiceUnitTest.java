package com.pandora.server.tests;

import com.pandora.server.repositories.GoalHomeRepository;
import com.pandora.server.repositories.GoalHomeSlotRepository;
import com.pandora.server.repositories.GoalRepository;
import com.pandora.server.schema.Goal;
import com.pandora.server.schema.GoalHome;
import com.pandora.server.schema.GoalHomeSlot;
import com.pandora.server.schema.GoalState;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.schema.Role;
import com.pandora.server.services.BusinessException;
import com.pandora.server.services.GoalService;
import com.pandora.server.services.PermissionEvaluator;
import com.pandora.server.services.PermissionService;
import org.junit.jupiter.api.Test;
import org.springframework.test.util.ReflectionTestUtils;

import java.time.Clock;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.Optional;
import java.util.ArrayList;
import java.util.List;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

class GoalServiceUnitTest {
    private final GoalRepository goals = mock(GoalRepository.class);
    private final GoalHomeRepository homes = mock(GoalHomeRepository.class);
    private final GoalHomeSlotRepository slots = mock(GoalHomeSlotRepository.class);
    private final PermissionService permissions = mock(PermissionService.class);
    private final Instant initial = Instant.parse("2026-01-01T00:00:00Z");
    private final Instant edited = Instant.parse("2026-01-02T00:00:00Z");
    private final PermissionEvaluator.UserFact actor = new PermissionEvaluator.UserFact(7, Role.ADMIN);
    private final GoalService service = new GoalService(goals, homes, slots,
            permissions, Clock.fixed(edited, ZoneOffset.UTC));

    private Goal existingGoal() {
        Goal goal = new Goal("原文", 3, initial);
        ReflectionTestUtils.setField(goal, "id", 42L);
        return goal;
    }

    @Test void readingReturnsIdentityContentCreatorTimeAndState() {
        Goal goal = existingGoal();
        when(goals.findActive(42)).thenReturn(Optional.of(goal));

        var result = service.get(actor, 42);

        assertEquals(42, result.id());
        assertEquals("原文", result.content());
        assertEquals(3, result.creatorId());
        assertEquals(initial, result.editedAt());
        assertEquals(GoalState.IN_PROGRESS, result.state());
    }

    @Test void editChangesContentAndTimeButPreservesIdentity() {
        Goal goal = existingGoal();
        when(goals.lockActive(42)).thenReturn(Optional.of(goal));

        var result = service.edit(actor, 42, "新原文");

        assertEquals(42, result.id());
        assertEquals(3, result.creatorId());
        assertEquals("新原文", result.content());
        assertEquals(edited, result.editedAt());
        assertEquals(GoalState.IN_PROGRESS, result.state());
    }

    @Test void rejectedEditLeavesExistingGoalUnchanged() {
        Goal goal = existingGoal();
        when(goals.findActive(42)).thenReturn(Optional.of(goal));
        var before = service.get(actor, 42);

        assertEquals(400, assertThrows(BusinessException.class,
                () -> service.edit(actor, 42, "  ")).status());

        assertEquals(before, service.get(actor, 42));
        verify(goals, never()).lockActive(anyLong());
    }

    @Test void archivePreservesGoalIdentityAndCompactsConfiguredSlots() {
        Goal goal = existingGoal();
        GoalHome home = mock(GoalHome.class);
        List<GoalHomeSlot> ordered = new ArrayList<>();
        for (int i = 0; i < 10; i++) ordered.add(mock(GoalHomeSlot.class));
        when(home.getRevision()).thenReturn(5L);
        when(homes.lockRoot()).thenReturn(home);
        when(goals.lockActive(42)).thenReturn(Optional.of(goal));
        when(slots.lockOrdered()).thenReturn(ordered);
        when(ordered.get(0).getGoalId()).thenReturn(42L);
        when(ordered.get(1).getGoalId()).thenReturn(99L);
        for (int i = 2; i < 10; i++) when(ordered.get(i).isDisabled()).thenReturn(true);

        var result = service.archive(actor, 42, 5);

        assertEquals(42, result.id());
        assertEquals("原文", result.content());
        assertEquals(3, result.creatorId());
        assertEquals(GoalState.ARCHIVED, result.state());
        assertEquals(edited, result.editedAt());
        verify(ordered.get(0)).assign(99L);
        for (int i = 1; i < 10; i++) verify(ordered.get(i)).assign(null);
        verify(home).advance();
    }

    @Test void disablingConfiguredGoalCompactsWithoutSelectingReplacement() {
        Goal goal = existingGoal();
        GoalHome home = mock(GoalHome.class);
        List<GoalHomeSlot> ordered = new ArrayList<>();
        for (int i = 0; i < 10; i++) ordered.add(mock(GoalHomeSlot.class));
        when(home.getRevision()).thenReturn(5L);
        when(homes.lockRoot()).thenReturn(home);
        when(goals.lockActive(42)).thenReturn(Optional.of(goal));
        when(slots.lockOrdered()).thenReturn(ordered);
        when(ordered.get(0).getGoalId()).thenReturn(42L);
        when(ordered.get(1).getGoalId()).thenReturn(99L);
        for (int i = 2; i < 10; i++) when(ordered.get(i).isDisabled()).thenReturn(true);

        service.disable(actor, 42, 5);

        assertTrue(goal.isDisabled());
        verify(ordered.get(0)).assign(99L);
        for (int i = 1; i < 10; i++) verify(ordered.get(i)).assign(null);
        verify(home).advance();
    }

    @Test void duplicateAndOversizedConfigurationAreRejectedBeforeChanges() {
        for (List<Long> ids : List.of(List.of(42L, 42L),
                java.util.stream.LongStream.rangeClosed(1, 11).boxed().toList())) {
            BusinessException error = assertThrows(BusinessException.class,
                    () -> service.configure(actor, 0, ids));
            assertEquals("VALIDATION_FAILED", error.code());
            assertEquals(400, error.status());
            assertTrue(error.fields().containsKey("goalIds"));
        }
        verifyNoInteractions(goals, homes, slots);
    }

    @Test void missingGoalAndForbiddenEditHaveDifferentSafeErrors() {
        when(goals.findActive(99)).thenReturn(Optional.empty());
        when(goals.findActive(42)).thenReturn(Optional.of(existingGoal()));
        assertEquals("原文", service.get(actor, 42).content());
        BusinessException missing = assertThrows(BusinessException.class, () -> service.get(actor, 99));
        assertEquals("NOT_FOUND", missing.code());
        assertEquals(404, missing.status());

        doThrow(BusinessException.forbidden()).when(permissions).require(eq(actor),
                eq(PermissionOperation.edit), eq(PermissionResource.goal), any());
        BusinessException forbidden = assertThrows(BusinessException.class,
                () -> service.edit(actor, 42, "目标原文"));
        assertEquals("FORBIDDEN", forbidden.code());
        assertEquals(403, forbidden.status());
        assertFalse(forbidden.getMessage().contains("目标原文"));
        verify(goals, never()).lockActive(anyLong());
    }

    @Test void emptyGoalCollectionReturnsZeroAndAnEmptyLastPage() {
        when(goals.countActive(null)).thenReturn(0L);

        assertEquals(0, service.count(actor));
        var page = service.page(actor, null, 0, 20);
        assertEquals(0, page.total());
        assertTrue(page.items().isEmpty());
        assertTrue(page.last());
        verify(goals, never()).page(any(), any());
    }
}
