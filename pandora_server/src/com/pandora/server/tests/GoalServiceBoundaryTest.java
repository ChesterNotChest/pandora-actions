package com.pandora.server.tests;

import com.pandora.server.repositories.GoalHomeRepository;
import com.pandora.server.repositories.GoalHomeSlotRepository;
import com.pandora.server.repositories.GoalRepository;
import com.pandora.server.requests.GoalHomeView;
import com.pandora.server.schema.Goal;
import com.pandora.server.schema.GoalHome;
import com.pandora.server.schema.GoalHomeSlot;
import com.pandora.server.schema.GoalState;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.schema.Role;
import com.pandora.server.services.AdminAuditRecorder;
import com.pandora.server.services.BusinessException;
import com.pandora.server.services.GoalService;
import com.pandora.server.services.PermissionEvaluator;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.UserFacts;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.test.util.ReflectionTestUtils;

import java.time.Clock;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;
import java.util.concurrent.atomic.AtomicReference;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;

/** 目标核心函数的正常、边界与异常输入分区，补充 GoalServiceUnitTest 未直接覆盖的路径。 */
class GoalServiceBoundaryTest {

    private final GoalRepository goals = mock(GoalRepository.class);
    private final GoalHomeRepository homes = mock(GoalHomeRepository.class);
    private final GoalHomeSlotRepository slots = mock(GoalHomeSlotRepository.class);
    private final PermissionService permissions = mock(PermissionService.class);
    private final Instant initial = Instant.parse("2026-01-01T00:00:00Z");
    private final Instant edited = Instant.parse("2026-01-02T00:00:00Z");
    private final PermissionEvaluator.UserFact actor =
            new PermissionEvaluator.UserFact(7, Role.ADMIN);
    private final UserFacts users = mock(UserFacts.class);
    private final GoalService service = new GoalService(goals, homes, slots,
            permissions, Clock.fixed(edited, ZoneOffset.UTC), AdminAuditRecorder.NOOP, users);

    @BeforeEach void creatorExistsByDefault() {
        when(users.exists(anyLong())).thenReturn(true);
    }

    private Goal goal(long id, String content, GoalState state) {
        Goal goal = new Goal(content, 3, initial);
        ReflectionTestUtils.setField(goal, "id", id);
        if (state == GoalState.ARCHIVED) goal.archive(initial);
        return goal;
    }

    private GoalHome home(long revision) {
        GoalHome home = mock(GoalHome.class);
        when(home.getRevision()).thenReturn(revision);
        when(homes.lockRoot()).thenReturn(home);
        return home;
    }

    private List<GoalHomeSlot> slots(int enabled, long... goalIds) {
        List<GoalHomeSlot> ordered = new ArrayList<>();
        for (int i = 0; i < 10; i++) {
            GoalHomeSlot slot = mock(GoalHomeSlot.class);
            AtomicReference<Long> value = new AtomicReference<>(i < enabled ? goalIds[i] : null);
            when(slot.getGoalId()).thenAnswer(ignored -> value.get());
            when(slot.isDisabled()).thenAnswer(ignored -> value.get() == null);
            doAnswer(invocation -> {
                value.set(invocation.getArgument(0));
                return null;
            }).when(slot).assign(any());
            ordered.add(slot);
        }
        when(slots.lockOrdered()).thenReturn(ordered);
        return ordered;
    }

    @Test void getRejectsMissingAndForbiddenWithStableCodes() {
        when(goals.findActive(42)).thenReturn(Optional.of(goal(42, "原文", GoalState.IN_PROGRESS)));
        assertEquals("原文", service.get(actor, 42).content());

        BusinessException missing = assertThrows(BusinessException.class,
                () -> service.get(actor, 99));
        assertEquals("NOT_FOUND", missing.code());
        assertEquals(404, missing.status());

        for (long invalid : new long[]{0L, -1L}) {
            when(goals.findActive(invalid)).thenReturn(Optional.empty());
            assertEquals("NOT_FOUND", assertThrows(BusinessException.class,
                    () -> service.get(actor, invalid)).code());
        }

        doThrow(BusinessException.forbidden()).when(permissions).require(eq(actor),
                eq(PermissionOperation.view), eq(PermissionResource.goal), any());
        BusinessException forbidden = assertThrows(BusinessException.class,
                () -> service.get(actor, 42));
        assertEquals("FORBIDDEN", forbidden.code());
        assertEquals(403, forbidden.status());
    }

    @Test void countReturnsZeroAndPropagatesPermissionDenial() {
        when(goals.countActive(null)).thenReturn(0L);
        assertEquals(0, service.count(actor));

        when(goals.countActive(null)).thenReturn(3L);
        assertEquals(3, service.count(actor));

        doThrow(BusinessException.forbidden()).when(permissions).require(eq(actor),
                eq(PermissionOperation.view), eq(PermissionResource.goal), any());
        assertEquals("FORBIDDEN", assertThrows(BusinessException.class,
                () -> service.count(actor)).code());
    }

    @Test void createPersistsCreatorAndServerTimeAndRejectsBlankOrForbiddenInput() {
        when(goals.save(any())).thenAnswer(invocation -> {
            Goal saved = invocation.getArgument(0);
            ReflectionTestUtils.setField(saved, "id", 42L);
            return saved;
        });
        var created = service.create(actor, "目标原文");
        assertEquals(42, created.id());
        assertEquals("目标原文", created.content());
        assertEquals(actor.id(), created.creatorId());
        assertEquals(edited, created.editedAt());
        assertEquals(GoalState.IN_PROGRESS, created.state());

        BusinessException blank = assertThrows(BusinessException.class,
                () -> service.create(actor, "   "));
        assertEquals("VALIDATION_FAILED", blank.code());
        assertTrue(blank.fields().containsKey("content"));

        doThrow(BusinessException.forbidden()).when(permissions).require(eq(actor),
                eq(PermissionOperation.edit), eq(PermissionResource.goal), any());
        assertEquals("FORBIDDEN", assertThrows(BusinessException.class,
                () -> service.create(actor, "不得写入")).code());
    }

    @Test void createAcceptsSingleNonBlankContentBoundary() {
        when(goals.save(any())).thenAnswer(invocation -> {
            Goal saved = invocation.getArgument(0);
            ReflectionTestUtils.setField(saved, "id", 43L);
            return saved;
        });

        var created = service.create(actor, "x");

        assertEquals(43, created.id());
        assertEquals("x", created.content());
        assertEquals(edited, created.editedAt());
    }

    @Test void createRejectsMissingCreatorBeforeWritingAndAcceptsExistingCreator() {
        when(users.exists(actor.id())).thenReturn(false);

        BusinessException missing = assertThrows(BusinessException.class,
                () -> service.create(actor, "孤立目标"));

        assertEquals("NOT_FOUND", missing.code());
        assertEquals(404, missing.status());
        verify(goals, never()).save(any());

        when(users.exists(actor.id())).thenReturn(true);
        when(goals.save(any())).thenAnswer(invocation -> {
            Goal saved = invocation.getArgument(0);
            ReflectionTestUtils.setField(saved, "id", 44L);
            return saved;
        });
        assertEquals(actor.id(), service.create(actor, "有效目标").creatorId());
    }

    @Test void editMissingGoalIsNotFoundAfterPermissionCheck() {
        when(goals.lockActive(99)).thenReturn(Optional.empty());
        BusinessException missing = assertThrows(BusinessException.class,
                () -> service.edit(actor, 99, "新原文"));
        assertEquals("NOT_FOUND", missing.code());
        assertEquals(404, missing.status());
    }

    @Test void editAcceptsSingleCharacterContentBoundary() {
        Goal goal = goal(42, "原文", GoalState.IN_PROGRESS);
        when(goals.lockActive(42)).thenReturn(Optional.of(goal));

        var result = service.edit(actor, 42, "x");

        assertEquals("x", result.content());
        assertEquals(edited, result.editedAt());
        assertEquals(42, result.id());
    }

    @Test void disableRejectsStaleRevisionAndMissingGoal() {
        GoalHome home = home(5);
        BusinessException stale = assertThrows(BusinessException.class,
                () -> service.disable(actor, 42, 4));
        assertEquals("STATE_CONFLICT", stale.code());
        verify(goals, never()).lockActive(anyLong());

        when(goals.lockActive(42)).thenReturn(Optional.empty());
        BusinessException missing = assertThrows(BusinessException.class,
                () -> service.disable(actor, 42, 5));
        assertEquals("NOT_FOUND", missing.code());
        verify(home, never()).advance();
    }

    @Test void disableArchivedGoalIsIdempotentButStillAdvancesConfiguration() {
        GoalHome home = home(5);
        Goal archived = goal(42, "原文", GoalState.ARCHIVED);
        when(goals.lockActive(42)).thenReturn(Optional.of(archived));
        slots(0);
        service.disable(actor, 42, 5);
        assertTrue(archived.isDisabled());
        verify(home).advance();
    }

    @Test void configureEmptyAndTenItemBoundariesSucceed() {
        GoalHome home = home(5);
        List<GoalHomeSlot> ordered = slots(0);
        when(goals.lockActive(anyLong())).thenAnswer(invocation ->
                Optional.of(goal(invocation.getArgument(0), "目标", GoalState.IN_PROGRESS)));

        GoalHomeView empty = service.configure(actor, 5, List.of());
        assertTrue(empty.goals().isEmpty());
        verify(ordered.get(0)).assign(null);

        List<Long> ten = java.util.stream.LongStream.rangeClosed(1, 10).boxed().toList();
        GoalHomeView full = service.configure(actor, 5, ten);
        assertEquals(10, full.goals().size());
        for (int i = 0; i < 10; i++) verify(ordered.get(i)).assign((long) (i + 1));
        verify(home, times(2)).advance();
    }

    @Test void configureRejectsArchivedReferenceWithoutAdvancingHome() {
        GoalHome home = home(5);
        when(goals.lockActive(42)).thenReturn(Optional.of(goal(42, "原文", GoalState.ARCHIVED)));
        BusinessException conflict = assertThrows(BusinessException.class,
                () -> service.configure(actor, 5, List.of(42L)));
        assertEquals("STATE_CONFLICT", conflict.code());
        assertEquals(409, conflict.status());
        verify(home, never()).advance();
        verify(slots, never()).lockOrdered();
    }

    @Test void homeReturnsOrderedActiveSlotsAndEmptyConfiguration() {
        GoalHome home = home(7);
        when(goals.lockActive(42)).thenReturn(Optional.of(goal(42, "第一", GoalState.IN_PROGRESS)));
        when(goals.lockActive(99)).thenReturn(Optional.of(goal(99, "第二", GoalState.IN_PROGRESS)));
        slots(2, 42L, 99L);

        GoalHomeView view = service.home(actor);
        assertEquals(7, view.revision());
        assertEquals(List.of(42L, 99L),
                view.goals().stream().map(item -> item.id()).toList());

        slots(0);
        assertTrue(service.home(actor).goals().isEmpty());
    }

    @Test void homeReturnsTenConfiguredSlotsAtCapacityBoundary() {
        home(7);
        when(goals.lockActive(anyLong())).thenAnswer(invocation ->
                Optional.of(goal(invocation.getArgument(0), "目标", GoalState.IN_PROGRESS)));
        long[] ids = java.util.stream.LongStream.rangeClosed(1, 10).toArray();
        slots(10, ids);

        GoalHomeView view = service.home(actor);

        assertEquals(10, view.goals().size());
        assertEquals(List.of(1L, 2L, 3L, 4L, 5L, 6L, 7L, 8L, 9L, 10L),
                view.goals().stream().map(item -> item.id()).toList());
    }

    @Test void homeRejectsOperationWithoutViewPermission() {
        doThrow(BusinessException.forbidden()).when(permissions).require(eq(actor),
                eq(PermissionOperation.view), eq(PermissionResource.goal), any());

        BusinessException forbidden = assertThrows(BusinessException.class,
                () -> service.home(actor));

        assertEquals("FORBIDDEN", forbidden.code());
        assertEquals(403, forbidden.status());
        verifyNoInteractions(homes, slots);
    }

    @Test void homeRejectsMissingRootAndArchivedReferenceAsServerInvariant() {
        when(homes.lockRoot()).thenReturn(null);
        assertThrows(IllegalStateException.class, () -> service.home(actor));

        home(7);
        when(goals.lockActive(42)).thenReturn(Optional.of(goal(42, "已归档", GoalState.ARCHIVED)));
        slots(1, 42L);
        assertThrows(IllegalStateException.class, () -> service.home(actor));
    }
}
