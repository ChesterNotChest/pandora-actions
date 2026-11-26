package com.pandora.server.tests.GoalTest;

import com.pandora.server.tests.*;

import com.pandora.server.repositories.GoalRepository.GoalHomeRepository;
import com.pandora.server.repositories.GoalRepository.GoalHomeSlotRepository;
import com.pandora.server.repositories.GoalRepository.GoalRepository;
import com.pandora.server.requests.GoalHomeView;
import com.pandora.server.schema.Goal;
import com.pandora.server.schema.GoalHome;
import com.pandora.server.schema.GoalHomeSlot;
import com.pandora.server.schema.GoalState;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.schema.Role;
import com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.GoalService;
import com.pandora.server.services.PermissionEvaluator;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.UserModule.UserFacts;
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

// 修改输入：改本方法 service.get 的目标编号 42、99、0、-1，以及 findActive 返回的目标数据。
// 权限拒绝前置在本方法内通过 permissions.require 设置，改后需同步调整 404/403 断言。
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

// 修改输入：改 countActive(null) 的 0 和 3 返回值，以及 permissions.require 的拒绝配置。
// 改计数或权限后需同步调整 count 结果和 403 断言。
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

// 修改输入：改本方法三次 service.create 的原文，以及 save 回填的 id 42。
// 权限拒绝前置由 permissions.require 设置，改原文或权限后需同步调整 400/403 断言。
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

// 修改输入：改 service.create(actor, "x") 的单字符原文和 save 回填的 id 43。
// 若改成长文本，需同步调整 content 与 id 断言。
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

// 修改输入：改 users.exists 的返回值和两次 service.create 的原文。
// 默认 false 分支使用“孤立目标”，true 分支使用“有效目标”，改后需同步调整 404 与 save 断言。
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

// 修改输入：改 service.edit(actor, 99, "新原文") 的目标编号和原文；lockActive 的空结果也在本方法设置。
// 改编号后需同步调整 404 断言。
    @Test void editMissingGoalIsNotFoundAfterPermissionCheck() {
        when(goals.lockActive(99)).thenReturn(Optional.empty());
        BusinessException missing = assertThrows(BusinessException.class,
                () -> service.edit(actor, 99, "新原文"));
        assertEquals("NOT_FOUND", missing.code());
        assertEquals(404, missing.status());
    }

// 修改输入：改 service.edit(actor, 42, "x") 的目标编号和单字符原文，以及 goal(...) 里的默认原文与状态。
// 改前置目标后需同步调整 content、editedAt 和 id 断言。
    @Test void editAcceptsSingleCharacterContentBoundary() {
        Goal goal = goal(42, "原文", GoalState.IN_PROGRESS);
        when(goals.lockActive(42)).thenReturn(Optional.of(goal));

        var result = service.edit(actor, 42, "x");

        assertEquals("x", result.content());
        assertEquals(edited, result.editedAt());
        assertEquals(42, result.id());
    }

// 修改输入：改两个 service.disable 调用的目标编号和请求版本，以及 home(5) 的当前版本。
// 旧版本分支和缺失目标分支的返回由本方法内 mock 设置，改后需同步调整 409/404 断言。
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

// 修改输入：改 service.disable(actor, 42, 5) 的目标编号和请求版本，以及 goal(42, "原文", ARCHIVED) 的状态。
// 改目标或状态后需同步调整 isDisabled 与 advance 断言。
    @Test void disableArchivedGoalIsIdempotentButStillAdvancesConfiguration() {
        GoalHome home = home(5);
        Goal archived = goal(42, "原文", GoalState.ARCHIVED);
        when(goals.lockActive(42)).thenReturn(Optional.of(archived));
        slots(0);
        service.disable(actor, 42, 5);
        assertTrue(archived.isDisabled());
        verify(home).advance();
    }

// 修改输入：改数据集 new int[]{0,1,5,9,10} 中的配置数量，step 为 1；ids 从 1 到 count 生成。
// 目标均通过 goal(...) 构造为进行中，改数量后需同步调整返回数量、槽位 assign 与 advance 次数断言。
    @Test void configureEmptyAndTenItemBoundariesSucceed() {
        GoalHome home = home(5);
        when(goals.lockActive(anyLong())).thenAnswer(invocation ->
                Optional.of(goal(invocation.getArgument(0), "目标", GoalState.IN_PROGRESS)));

        // 配置条数合法区间 [0,10] 的五点：min、min+1、nominal、max-1、max。
        for (int count : new int[]{0, 1, 5, 9, 10}) {
            List<GoalHomeSlot> ordered = slots(0);
            List<Long> ids = java.util.stream.LongStream.rangeClosed(1, count).boxed().toList();

            GoalHomeView result = service.configure(actor, 5, ids);

            assertEquals(count, result.goals().size());
            for (int i = 0; i < 10; i++) {
                Long expected = i < count ? Long.valueOf(i + 1) : null;
                verify(ordered.get(i)).assign(expected);
            }
        }
        verify(home, times(5)).advance();
    }

// 修改输入：改 service.configure 的配置版本、编号列表 [42] 和 goal(42, "原文", ARCHIVED) 的已归档状态。
// 改编号或状态后需同步调整 409、advance 和 lockOrdered 未调用断言。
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

// 修改输入：改 permissions.require 的拒绝配置以及 service.page 的状态、页码、每页数量。
// 改权限前置后需同步调整 403 与 goals 零交互断言。
    @Test void pageRejectsOperationWithoutViewPermissionBeforeCounting() {
        doThrow(BusinessException.forbidden()).when(permissions).require(eq(actor),
                eq(PermissionOperation.view), eq(PermissionResource.goal), any());

        BusinessException forbidden = assertThrows(BusinessException.class,
                () -> service.page(actor, null, 0, 20));

        assertEquals("FORBIDDEN", forbidden.code());
        assertEquals(403, forbidden.status());
        verifyNoInteractions(goals);
    }

// 修改输入：改 home(7) 的主页版本、slots(2, 42L, 99L) 的启用槽位与目标编号，以及两个 goal(...) 的原文和状态。
// 空配置分支由后续 slots(0) 设置，改槽位后需同步调整目标顺序和空列表断言。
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

// 修改输入：改 home(7) 的主页版本、1 至 10 的编号范围和 slots(10, ids) 的启用数量。
// 改容量后需同步调整目标数量与编号顺序断言。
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

// 修改输入：改 permissions.require 的拒绝配置；home 的查看权限前置在本方法设置。
// 改权限后需同步调整 403 与 homes/slots 零交互断言。
    @Test void homeRejectsOperationWithoutViewPermission() {
        doThrow(BusinessException.forbidden()).when(permissions).require(eq(actor),
                eq(PermissionOperation.view), eq(PermissionResource.goal), any());

        BusinessException forbidden = assertThrows(BusinessException.class,
                () -> service.home(actor));

        assertEquals("FORBIDDEN", forbidden.code());
        assertEquals(403, forbidden.status());
        verifyNoInteractions(homes, slots);
    }

// 修改输入：改 homes.lockRoot 的 null 返回、home(7) 的主页版本、slots(1, 42L) 与 goal(42, "已归档", ARCHIVED) 的前置。
// 改根或槽位状态后需同步调整系统内部错误断言。
    @Test void homeRejectsMissingRootAndArchivedReferenceAsServerInvariant() {
        when(homes.lockRoot()).thenReturn(null);
        assertThrows(IllegalStateException.class, () -> service.home(actor));

        home(7);
        when(goals.lockActive(42)).thenReturn(Optional.of(goal(42, "已归档", GoalState.ARCHIVED)));
        slots(1, 42L);
        assertThrows(IllegalStateException.class, () -> service.home(actor));
    }
}
