package com.pandora.server.tests.JournalTest;
import com.pandora.server.tests.integration.AnnotationMysqlTest;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.ArgumentMatchers.anyInt;



import com.pandora.server.services.UserModule.UserFactsPort;
import com.pandora.server.repositories.JournalRepository.JournalRepository;
import com.pandora.server.repositories.RolePermissionRepository.RolePermissionRepository;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.requests.PageResult;
import com.pandora.server.requests.JournalView;
import com.pandora.server.schema.Role;
import com.pandora.server.services.shared.BusinessDate;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.JournalModule.JournalAccess;
import com.pandora.server.services.JournalModule.JournalReader;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.TagTargetModule.TagProjection;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import java.util.Set;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.anyList;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;

/**
 * 日志读取门面的缺失输入与分页/日期边界。
 *
 * <p>只固定 {@link JournalReader} 自身先于仓储/权限的输入契约：
 * 0/不存在 id 必须 404；page 的 size=100、末页与越界页必须区分；
 * greenWall 与两个 subordinates 重载对逆序日期必须先 400。
 * 真实 SQL 的可见范围与标签批量装配仍由 JournalMysqlTest/AnnotationMysqlTest 覆盖。
 */
public class JournalReaderBoundaryTest {

    private static final LocalDate DAY = LocalDate.of(2026, 11, 17);
    private static final UserFact ACTOR = new UserFact(7L, Role.EMPLOYEE);

    private final JournalRepository journals = mock(JournalRepository.class);
    private final UserRepository authors = mock(UserRepository.class);
    private final UserFactsPort users = mock(UserFactsPort.class);
    private final JournalAccess access = mock(JournalAccess.class);
    private final BusinessDate dates = mock(BusinessDate.class);
    private final TagProjection tags = mock(TagProjection.class);
    private final JournalReader reader = new JournalReader(journals, authors, users, access, dates, tags);

    @Test
    @DisplayName("按 id 读取：0 与不存在的日志都在访问判定前返回 NOT_FOUND")
    void getMissingBoundaryIdsIsNotFound() {
        when(journals.find(0L)).thenReturn(Optional.empty());
        when(journals.find(404L)).thenReturn(Optional.empty());

        for (long id : new long[]{0L, 404L}) {
            BusinessException failure = assertThrows(BusinessException.class,
                    () -> reader.get(ACTOR, id));
            assertEquals("NOT_FOUND", failure.code());
            assertEquals(404, failure.status());
        }
        verifyNoInteractions(access, users, tags);
    }

    @Test
    @DisplayName("最近十天：缺省窗口包含今天并排除第十天之前")
    void recentUsesInclusiveTenDayWindow() {
        JournalRepository.Scope scope = new JournalRepository.Scope(7L, false, Set.of());
        when(dates.today()).thenReturn(DAY);
        when(users.find(7L)).thenReturn(Optional.of(ACTOR));
        when(access.scope(ACTOR)).thenReturn(scope);
        when(journals.count(scope, 7L, DAY.minusDays(9), DAY)).thenReturn(0L);

        PageResult<JournalView> result = reader.recent(ACTOR, 7L, 0, 20);

        assertTrue(result.items().isEmpty());
        assertTrue(result.last());
        verify(journals).count(scope, 7L, DAY.minusDays(9), DAY);
    }

    @Test
    @DisplayName("下级日志缺省窗口：从今天往前九天，不读取窗口外页")
    void subordinateDefaultWindowUsesInclusiveTenDays() {
        JournalRepository.Scope scope = new JournalRepository.Scope(7L, false, Set.of());
        when(dates.today()).thenReturn(DAY);
        when(access.scope(ACTOR)).thenReturn(scope);
        when(journals.countSubordinates(scope, 7L, DAY.minusDays(9), DAY)).thenReturn(0L);

        var result = reader.subordinates(ACTOR, null, null, 0, 20);

        assertTrue(result.items().isEmpty());
        assertTrue(result.last());
        verify(journals).countSubordinates(scope, 7L, DAY.minusDays(9), DAY);
        verifyNoInteractions(tags);
    }

    @Test
    @DisplayName("分页：size=100 的末页与越界页不读取越界行，last 判据准确")
    void pageHandlesMaxSizeAndOutOfRange() {
        JournalRepository.Scope scope = new JournalRepository.Scope(7L, false, Set.of());
        JournalView row = new JournalView(77L, "原文", 7L, DAY);
        when(users.find(7L)).thenReturn(Optional.of(ACTOR));
        when(access.scope(ACTOR)).thenReturn(scope);
        when(journals.count(scope, 7L, DAY, DAY)).thenReturn(101L);
        when(journals.page(scope, 7L, DAY, DAY, 0, 50)).thenReturn(List.of(row));
        when(journals.page(scope, 7L, DAY, DAY, 0, 99)).thenReturn(List.of(row));
        when(journals.page(scope, 7L, DAY, DAY, 0, 100)).thenReturn(List.of(row));
        when(journals.page(scope, 7L, DAY, DAY, 100, 100)).thenReturn(List.of(row));
        when(tags.journals(anyList())).thenAnswer(invocation -> invocation.getArgument(0));

        PageResult<JournalView> half = reader.page(ACTOR, 7L, DAY, DAY, 0, 50);
        assertEquals(List.of(row), half.items());
        assertFalse(half.last(), "每页 50 时只消费 50/101，仍有下一页");

        PageResult<JournalView> nearMax = reader.page(ACTOR, 7L, DAY, DAY, 0, 99);
        assertEquals(List.of(row), nearMax.items());
        assertFalse(nearMax.last(), "每页 99 时只消费 99/101，仍有下一页");

        PageResult<JournalView> first = reader.page(ACTOR, 7L, DAY, DAY, 0, 100);
        assertEquals(List.of(row), first.items());
        assertFalse(first.last(), "第 0 页只消费 100/101，仍有下一页");

        PageResult<JournalView> last = reader.page(ACTOR, 7L, DAY, DAY, 1, 100);
        assertEquals(List.of(row), last.items());
        assertTrue(last.last(), "offset=100 后剩余 1 条，已到末页");

        PageResult<JournalView> beyond = reader.page(ACTOR, 7L, DAY, DAY, 2, 100);
        assertTrue(beyond.items().isEmpty());
        assertTrue(beyond.last());
        verify(journals, never()).page(scope, 7L, DAY, DAY, 200, 100);
    }

    @Test
    @DisplayName("分页：非法页码与页大小在读取创建人前返回 400")
    void pageRejectsInvalidPagingBeforeReadingCreator() {
        for (int[] value : new int[][]{{-1, 20}, {0, 0}, {0, 101}}) {
            BusinessException failure = assertThrows(BusinessException.class,
                    () -> reader.page(ACTOR, 7L, DAY, DAY, value[0], value[1]));
            assertEquals(400, failure.status());
        }
        verifyNoInteractions(journals, users, access, tags);
    }

    @Test
    @DisplayName("下级列表：jrnl 查看准则 stp 时返回 403，不读取日志表")
    void subordinateListRejectsNoJournalViewCriterion() {
        RolePermissionRepository permissionRows = mock(RolePermissionRepository.class);
        when(permissionRows.findActive(Role.EMPLOYEE, "view", "jrnl"))
                .thenReturn(Optional.empty());
        UserFactsPort facts = mock(UserFactsPort.class);
        JournalAccess deniedAccess = new JournalAccess(
                new PermissionService(permissionRows, authorization -> 0L, facts), facts);
        JournalReader deniedReader = new JournalReader(
                journals, authors, facts, deniedAccess, dates, tags);
        when(dates.today()).thenReturn(DAY);

        BusinessException failure = assertThrows(BusinessException.class,
                () -> deniedReader.subordinates(ACTOR, null, null, 0, 20));

        assertEquals("FORBIDDEN", failure.code());
        assertEquals(403, failure.status());
        verifyNoInteractions(journals);
    }

    @Test
    @DisplayName("绿墙聚合：无 jrnl 查看权返回 403，且不读取日志仓储")
    void greenWallRejectsNoJournalViewCriterionWithoutReadingRepository() {
        RolePermissionRepository permissionRows = mock(RolePermissionRepository.class);
        when(permissionRows.findActive(Role.EMPLOYEE, "view", "jrnl"))
                .thenReturn(Optional.empty());
        UserFactsPort facts = mock(UserFactsPort.class);
        JournalAccess deniedAccess = new JournalAccess(
                new PermissionService(permissionRows, authorization -> 0L, facts), facts);
        JournalReader deniedReader = new JournalReader(
                journals, authors, facts, deniedAccess, dates, tags);

        BusinessException failure = assertThrows(BusinessException.class,
                () -> deniedReader.greenWall(ACTOR, DAY, DAY));

        assertEquals("FORBIDDEN", failure.code());
        assertEquals(403, failure.status());
        verifyNoInteractions(journals, authors, tags);
    }

    @Test
    @DisplayName("绿墙八个月范围原样传递仓储")
    void greenWallAcceptsEightCalendarMonthRange() {
        LocalDate start = LocalDate.of(2026, 4, 1);
        JournalRepository.Scope scope = new JournalRepository.Scope(7L, false, Set.of());
        when(access.scope(ACTOR)).thenReturn(scope);
        reader.greenWall(ACTOR, start, DAY);
        verify(journals).greenWall(scope, start, DAY);
    }

    @Test
    @DisplayName("日期区间：greenWall、5 参和 6 参 subordinates 对逆序日期均先 400")
    void reversedRangesAreRejectedBeforeScopeOrRead() {
        when(dates.today()).thenReturn(DAY);

        assertDateValidation(() -> reader.greenWall(ACTOR, DAY, DAY.minusDays(1)));
        assertDateValidation(() -> reader.subordinates(ACTOR, DAY, DAY.minusDays(1), 0, 20));
        assertDateValidation(() -> reader.subordinates(ACTOR, DAY, DAY.minusDays(1), "张三", 0, 20));

        verifyNoInteractions(journals, users, access, tags);
    }

    private static void assertDateValidation(Runnable action) {
        BusinessException failure = assertThrows(BusinessException.class, action::run);
        assertEquals(400, failure.status());
        assertEquals("VALIDATION_FAILED", failure.code());
    }

    @Test
    @DisplayName("下级分页：合法 size 1/2/50/99/100 原样传仓储，total/last 按边界判断")
    void subordinateListPassesValidSizesToRepositoryAndComputesTotalLast() {
        JournalRepository.Scope scope = new JournalRepository.Scope(7L, false, Set.of());
        JournalView row = new JournalView(88L, "下级原文", 8L, DAY);
        when(access.scope(ACTOR)).thenReturn(scope);
        when(journals.countSubordinates(scope, 7L, DAY, DAY)).thenReturn(100L);
        when(tags.journals(anyList())).thenAnswer(invocation -> invocation.getArgument(0));

        for (int size : new int[]{1, 2, 50, 99, 100}) {
            when(journals.pageSubordinates(scope, 7L, DAY, DAY, 0, size)).thenReturn(List.of(row));

            var result = reader.subordinates(ACTOR, DAY, DAY, null, 0, size);

            assertEquals(100L, result.total());
            assertEquals(size, result.size());
            assertEquals(size >= 100, result.last(), "total=100 时只有 size=100 的首页到末页");
            assertEquals(1, result.items().size());
            verify(journals).pageSubordinates(scope, 7L, DAY, DAY, 0, size);
        }
    }

    @Test
    @DisplayName("下级分页：size=0/101 返回 400，且不读取仓储、范围、标签与业务日期")
    void subordinateListRejectsInvalidSizesBeforeRepositoryRead() {
        for (int size : new int[]{0, 101}) {
            BusinessException failure = assertThrows(BusinessException.class,
                    () -> reader.subordinates(ACTOR, DAY, DAY, null, 0, size));
            assertEquals(400, failure.status());
            assertEquals("VALIDATION_FAILED", failure.code());
        }
        verifyNoInteractions(journals, users, access, tags, dates);
    }

    @Test
    @DisplayName("超大偏移且总数更大时不读取仓储且 last=true")
    void overflowingOffsetWithHugeTotalSkipsQuery() {
        JournalRepository.Scope scope = new JournalRepository.Scope(7L, false, Set.of());
        when(users.find(7L)).thenReturn(Optional.of(ACTOR));
        when(access.scope(ACTOR)).thenReturn(scope);
        when(journals.count(scope, 7L, DAY, DAY)).thenReturn(4_000_000_000L);

        PageResult<JournalView> result = reader.page(ACTOR, 7L, DAY, DAY, 30_000_000, 100);

        assertTrue(result.items().isEmpty());
        assertTrue(result.last());
        verify(journals, never()).page(any(), anyLong(), any(), any(), anyInt(), anyInt());
    }

}
