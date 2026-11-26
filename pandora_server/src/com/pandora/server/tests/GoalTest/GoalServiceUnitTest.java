package com.pandora.server.tests.GoalTest;

import com.pandora.server.tests.*;

import com.pandora.server.repositories.GoalRepository.GoalHomeRepository;
import com.pandora.server.repositories.GoalRepository.GoalHomeSlotRepository;
import com.pandora.server.repositories.GoalRepository.GoalRepository;
import com.pandora.server.requests.GoalView;
import com.pandora.server.requests.PageResult;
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
import org.springframework.data.domain.PageRequest;
import org.springframework.test.util.ReflectionTestUtils;

import java.time.Clock;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.Arrays;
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
    private final UserFacts users = mock(UserFacts.class);
    private final GoalService service = new GoalService(goals, homes, slots,
            permissions, Clock.fixed(edited, ZoneOffset.UTC), AdminAuditRecorder.NOOP, users);

    @BeforeEach void creatorExistsByDefault() {
        when(users.exists(anyLong())).thenReturn(true);
    }

    private Goal existingGoal() {
        Goal goal = new Goal("原文", 3, initial);
        ReflectionTestUtils.setField(goal, "id", 42L);
        return goal;
    }

// 修改输入：改本方法 service.get(actor, 42) 中的目标编号，以及 existingGoal() 里设定的 id、原文、创建者、编辑时间和状态。
// 默认目标 id=42、原文=原文、创建者=3、状态=进行中在 existingGoal() 中生成。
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

// 修改输入：改本方法 service.edit(actor, 42, "新原文") 中的目标编号和原文。
// 默认目标 id、原文、创建者与编辑时间在 existingGoal() 中生成。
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

// 修改输入：改本方法 service.edit(actor, 42, "  ") 中的目标编号和空白原文；目标前置由 existingGoal() 生成。
// 若改掉空白值，需要同步调整本方法的 400 断言和 lockActive 未调用断言。
    @Test void rejectedEditLeavesExistingGoalUnchanged() {
        Goal goal = existingGoal();
        when(goals.findActive(42)).thenReturn(Optional.of(goal));
        var before = service.get(actor, 42);

        assertEquals(400, assertThrows(BusinessException.class,
                () -> service.edit(actor, 42, "  ")).status());

        assertEquals(before, service.get(actor, 42));
        verify(goals, never()).lockActive(anyLong());
    }

// 修改输入：改 service.archive(actor, 42, 5) 中的目标编号和配置版本，以及 ordered 槽位中 42/99 的目标编号。
// 默认目标、主页版本 5 和槽位数量在本方法内构造；改槽位后需同步调整 assign 与 advance 断言。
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

// 修改输入：改 service.disable(actor, 42, 5) 中的目标编号、配置版本，以及 ordered 槽位里的 42/99。
// 若改成未配置目标或不同槽位，需要同步调整 assign 和 advance 断言。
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

// 修改输入：改本方法数据集里的重复编号 [42,42] 和 1 至 11 的编号列表。
// 若要覆盖其它重复或超量边界，保持参数化列表结构并同步调整 400 与 goalIds 断言。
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

// 修改输入：改 countActive(null) 的返回值；若改非零，需同步调整本方法的 0、空列表和末页断言。
    @Test void emptyGoalCollectionReturnsZeroAndAnEmptyLastPage() {
        when(goals.countActive(null)).thenReturn(0L);

        assertEquals(0, service.count(actor));
        var page = service.page(actor, null, 0, 20);
        assertEquals(0, page.total());
        assertTrue(page.items().isEmpty());
        assertTrue(page.last());
        verify(goals, never()).page(any(), any());
    }

// 修改输入：改数据集 new int[][]{{-1,20},{0,0},{0,101}} 中的页码和每页数量。
// 改边界值后需同步调整字段名判断和 400 断言。
    @Test void pageRejectsNegativePageAndOutOfRangeSize() {
        for (int[] paging : new int[][]{{-1, 20}, {0, 0}, {0, 101}}) {
            BusinessException error = assertThrows(BusinessException.class,
                    () -> service.page(actor, null, paging[0], paging[1]));
            assertEquals("VALIDATION_FAILED", error.code());
            assertEquals(400, error.status());
            assertTrue(error.fields().containsKey(paging[0] < 0 ? "page" : "size"));
        }
        verifyNoInteractions(goals);
    }

// 修改输入：改数据集 new int[]{1,2,50,99,100} 中的每页数量，step 为 1。
// 若增加新值，保持合法范围 1 至 100，并同步检查末页断言。
    @Test void pageAcceptsBoundarySizesAndEmptyTotal() {
        when(goals.countActive(null)).thenReturn(0L);

        // [1,100] 的五点：min、min+1、nominal、max-1、max。
        for (int size : new int[]{1, 2, 50, 99, 100}) {
            PageResult<GoalView> page = service.page(actor, null, 0, size);
            assertEquals(0, page.page());
            assertEquals(size, page.size());
            assertEquals(0L, page.total());
            assertTrue(page.items().isEmpty());
            assertTrue(page.last());
        }
        verify(goals, never()).page(any(), any());
    }

// 修改输入：改数据集 new int[]{1,2,50,99,100} 中的每页数量，step 为 1；同时改 countActive 的返回总数。
// 改数据集后需同步调整仓储调用次数和仅 size=100 的末页断言。
    @Test void pageSendsFivePointSizesToRepositoryAndComputesExactLastPage() {
        GoalView item = new GoalView(1L, "一", 3L, initial, GoalState.IN_PROGRESS);
        when(goals.countActive(null)).thenReturn(100L);

        for (int size : new int[]{1, 2, 50, 99, 100}) {
            when(goals.page(null, PageRequest.of(0, size))).thenReturn(List.of(item));

            PageResult<GoalView> page = service.page(actor, null, 0, size);

            assertEquals(size, page.size());
            assertEquals(List.of(item), page.items());
            assertEquals(100L, page.total());
            if (size == 100) assertTrue(page.last());
            else assertFalse(page.last());
        }
        verify(goals, times(5)).page(isNull(), any());
    }

// 修改输入：改两次 service.page 调用中的状态、页码和每页数量，以及 countActive 返回的 40 和两页目标列表。
// 改页码或总数后需同步调整 last 断言。
    @Test void pageUsesStateFilterAndMarksExactLastBoundary() {
        GoalView firstItem = new GoalView(1L, "一", 3L, initial, GoalState.IN_PROGRESS);
        GoalView lastItem = new GoalView(21L, "二", 3L, initial, GoalState.IN_PROGRESS);
        when(goals.countActive(GoalState.IN_PROGRESS)).thenReturn(40L);
        when(goals.page(GoalState.IN_PROGRESS, PageRequest.of(0, 20))).thenReturn(List.of(firstItem));
        when(goals.page(GoalState.IN_PROGRESS, PageRequest.of(1, 20))).thenReturn(List.of(lastItem));

        PageResult<GoalView> first = service.page(actor, GoalState.IN_PROGRESS, 0, 20);
        assertEquals(List.of(firstItem), first.items());
        assertEquals(40L, first.total());
        assertFalse(first.last());

        PageResult<GoalView> last = service.page(actor, GoalState.IN_PROGRESS, 1, 20);
        assertEquals(List.of(lastItem), last.items());
        assertEquals(40L, last.total());
        assertTrue(last.last());
    }

// 修改输入：改 service.page(actor, null, 2, 20) 的页码、每页数量和 countActive 返回的 40。
// 若要测试最后一页之后，保持页码乘以每页数量不小于总数。
    @Test void pageReturnsEmptyBeyondLastPageWithoutQueryingRepository() {
        when(goals.countActive(null)).thenReturn(40L);

        PageResult<GoalView> page = service.page(actor, null, 2, 20);

        assertEquals(40L, page.total());
        assertTrue(page.items().isEmpty());
        assertTrue(page.last());
        verify(goals, never()).page(any(), any());
    }

// 修改输入：改 permissions.require 的拒绝配置，以及 write 列表中 edit/archive/disable/configure 的目标编号、配置版本和编号列表。
// 改权限前置后需同步调整 403 与 lockActive 未调用断言。
    @Test void viewAndEditPermissionsAreIndependent() {
        when(goals.findActive(42)).thenReturn(Optional.of(existingGoal()));
        doThrow(BusinessException.forbidden()).when(permissions).require(eq(actor),
                eq(PermissionOperation.edit), eq(PermissionResource.goal), any());

        assertEquals("原文", service.get(actor, 42).content());
        for (Runnable write : List.<Runnable>of(
                () -> service.edit(actor, 42, "不得保存"),
                () -> service.archive(actor, 42, 0),
                () -> service.disable(actor, 42, 0),
                () -> service.configure(actor, 0, List.of(42L)))) {
            BusinessException error = assertThrows(BusinessException.class, write::run);
            assertEquals("FORBIDDEN", error.code());
            assertEquals(403, error.status());
        }
        verify(goals, never()).lockActive(anyLong());
    }

// 修改输入：改本方法两个 service.archive 调用中的目标编号和请求版本，以及 home 的当前版本 5。
// 默认已归档目标由 existingGoal() 构造，改状态后需同步调整 409 与 advance 断言。
    @Test void archiveRejectsStaleRevisionAndArchivedGoal() {
        GoalHome home = mock(GoalHome.class);
        when(homes.lockRoot()).thenReturn(home);
        when(home.getRevision()).thenReturn(5L);

        BusinessException stale = assertThrows(BusinessException.class,
                () -> service.archive(actor, 42, 4L));
        assertEquals("STATE_CONFLICT", stale.code());
        assertEquals(409, stale.status());
        verify(goals, never()).lockActive(anyLong());

        Goal archived = existingGoal();
        archived.archive(initial);
        when(goals.lockActive(42)).thenReturn(Optional.of(archived));
        BusinessException alreadyArchived = assertThrows(BusinessException.class,
                () -> service.archive(actor, 42, 5L));
        assertEquals("STATE_CONFLICT", alreadyArchived.code());
        assertEquals(409, alreadyArchived.status());
        verify(home, never()).advance();
    }

// 修改输入：改数据集中的 [0]、[-1] 和 [null] 编号列表。
// 若要增加非法编号样例，保持集合参数化结构并同步调整 400 和 goalIds 断言。
    @Test void configureRejectsNonPositiveOrNullGoalIdsBeforeChanges() {
        for (List<Long> ids : List.of(List.of(0L), List.of(-1L),
                Arrays.asList((Long) null))) {
            BusinessException error = assertThrows(BusinessException.class,
                    () -> service.configure(actor, 0, ids));
            assertEquals("VALIDATION_FAILED", error.code());
            assertEquals(400, error.status());
            assertTrue(error.fields().containsKey("goalIds"));
        }
        verifyNoInteractions(goals, homes, slots);
    }

// 修改输入：改 service.create(actor, "  ") 中的空白原文。
// 若改成非空原文，需要同步调整 400、content 字段和 save 未调用断言。
    @Test void createRejectsBlankContentBeforeWrite() {
        BusinessException error = assertThrows(BusinessException.class,
                () -> service.create(actor, "  "));
        assertEquals("VALIDATION_FAILED", error.code());
        assertEquals(400, error.status());
        assertTrue(error.fields().containsKey("content"));
        verify(goals, never()).save(any());
    }
}
