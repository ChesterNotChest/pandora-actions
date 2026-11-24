package com.pandora.server.tests;

import com.pandora.server.ports.UserFactsPort;
import com.pandora.server.repositories.JournalRepository;
import com.pandora.server.repositories.RolePermissionRepository;
import com.pandora.server.repositories.TagRepository;
import com.pandora.server.repositories.TagTargetRepository;
import com.pandora.server.requests.PageResult;
import com.pandora.server.requests.TagView;
import com.pandora.server.schema.Journal;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.schema.Role;
import com.pandora.server.services.BusinessException;
import com.pandora.server.services.CommentService;
import com.pandora.server.services.JournalAccess;
import com.pandora.server.services.JournalWriter;
import com.pandora.server.services.PermissionEvaluator.ResourceFacts;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.TagService;
import com.pandora.server.services.TargetAccess;
import com.pandora.server.services.UserTeamPermission;
import com.pandora.server.services.UserTeamPermission.BaseAccess;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.test.util.ReflectionTestUtils;

import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import java.util.Set;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertSame;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.ArgumentMatchers.intThat;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

/**
 * B3 核心纯判定与分页边界。
 *
 * <p>这里只放不依赖数据库、且现有领域测试没有直接固定的输入分区：
 * 日志 24 小时窗口的端点、补写窗口 D-2/D-3、评论与标签分页上下界、
 * 日志资源事实委托、团队维护基准类别。数据库锁、事务与级联仍由 SQLite/MySQL
 * 集成测试覆盖，本类不冒充它们。
 */
class OrganizationJournalTagBoundaryTest {

    private static final Instant CREATED = Instant.parse("2026-11-17T00:00:00Z");

    @Test
    @DisplayName("日志可编辑窗口：毫秒五点覆盖，创建时刻闭区间、满 24 小时开区间")
    void journalEditWindowHasInclusiveStartAndExclusiveEnd() {
        long boundary = 24L * 60 * 60 * 1000;
        assertTrue(JournalAccess.isEditable(CREATED, CREATED), "elapsed=0ms 下界");
        assertTrue(JournalAccess.isEditable(CREATED, CREATED.plusMillis(1)), "elapsed=1ms");
        assertTrue(JournalAccess.isEditable(CREATED, CREATED.plusMillis(boundary / 2)),
                "代表值 12h");
        assertTrue(JournalAccess.isEditable(CREATED, CREATED.plusMillis(boundary - 1)),
                "上界前 1ms（23:59:59.999）");
        assertFalse(JournalAccess.isEditable(CREATED, CREATED.plusMillis(boundary)),
                "上界 24:00:00.000 必须拒绝");
        assertFalse(JournalAccess.isEditable(CREATED, CREATED.plusMillis(boundary + 1)),
                "上界后 1ms 必须拒绝");
    }

    @Test
    @DisplayName("日志可编辑窗口：空值和创建时刻晚于当前时刻都拒绝")
    void journalEditWindowRejectsNullAndFutureCreation() {
        assertFalse(JournalAccess.isEditable(null, CREATED));
        assertFalse(JournalAccess.isEditable(CREATED, null));
        assertFalse(JournalAccess.isEditable(CREATED, CREATED.minusMillis(1)),
                "负 elapsed 不是可编辑窗口");
    }

    @Test
    @DisplayName("业务日判定：同一天为真，空值和相邻日期为假")
    void journalTodayRequiresSameNonNullDate() {
        LocalDate today = LocalDate.of(2026, 11, 17);
        assertTrue(JournalAccess.isToday(today, today));
        assertFalse(JournalAccess.isToday(today.minusDays(1), today));
        assertFalse(JournalAccess.isToday(today, null));
        assertFalse(JournalAccess.isToday(null, today));
    }

    @Test
    @DisplayName("补写窗口：D、D-1、D-2 允许，D-3 与未来日期拒绝")
    void journalBackfillWindowCoversOnlyThreeBusinessDays() {
        LocalDate today = LocalDate.of(2026, 11, 17);
        assertTrue(JournalAccess.withinBackfillWindow(today, today));
        assertTrue(JournalAccess.withinBackfillWindow(today.minusDays(1), today));
        assertTrue(JournalAccess.withinBackfillWindow(today.minusDays(2), today));
        assertFalse(JournalAccess.withinBackfillWindow(today.minusDays(3), today));
        assertFalse(JournalAccess.withinBackfillWindow(today.plusDays(1), today));
        assertFalse(JournalAccess.withinBackfillWindow(null, today));
    }

    @Test
    @DisplayName("日志视图：身份、原文、日期与创建时刻原样保留，标签为空列表")
    void journalWriterViewKeepsIdentityAndOmitsTags() {
        Journal journal = new Journal("  原文  ", 7L, LocalDate.of(2026, 11, 17), CREATED);
        ReflectionTestUtils.setField(journal, "id", 77L);

        var view = JournalWriter.view(journal);

        assertEquals(77L, view.id());
        assertEquals("  原文  ", view.content(), "视图不得悄悄 trim 原文");
        assertEquals(7L, view.creatorId());
        assertEquals(LocalDate.of(2026, 11, 17), view.date());
        assertEquals(CREATED, view.createdAt());
        assertTrue(view.tags().isEmpty());
    }

    @Test
    @DisplayName("日志资源判定：委托权限服务时使用所有者事实，布尔结果原样返回")
    void journalAccessDelegatesWithOwnerFacts() {
        PermissionService permissions = mock(PermissionService.class);
        JournalAccess access = new JournalAccess(permissions, mock(UserFactsPort.class));
        UserFact actor = new UserFact(7L, Role.EMPLOYEE);
        UserFact owner = new UserFact(8L, Role.EMPLOYEE);
        ResourceFacts facts = ResourceFacts.ownedBy(owner);
        when(permissions.can(actor, PermissionOperation.view, PermissionResource.jrnl, facts))
                .thenReturn(true);

        assertTrue(access.can(actor, owner, PermissionOperation.view));
        verify(permissions).can(actor, PermissionOperation.view, PermissionResource.jrnl, facts);

        when(permissions.can(actor, PermissionOperation.edit, PermissionResource.jrnl, facts))
                .thenReturn(true);
        assertTrue(access.can(actor, owner, PermissionOperation.edit));
        verify(permissions).can(actor, PermissionOperation.edit, PermissionResource.jrnl, facts);

        access.require(actor, owner, PermissionOperation.edit);
        verify(permissions).require(actor, PermissionOperation.edit, PermissionResource.jrnl, facts);
    }

    @Test
    @DisplayName("日志资源判定：无权时 can 为假，require 原样抛出权限异常")
    void journalAccessPropagatesDenial() {
        PermissionService permissions = mock(PermissionService.class);
        JournalAccess access = new JournalAccess(permissions, mock(UserFactsPort.class));
        UserFact actor = new UserFact(7L, Role.EMPLOYEE);
        UserFact owner = new UserFact(8L, Role.EMPLOYEE);
        ResourceFacts facts = ResourceFacts.ownedBy(owner);
        when(permissions.can(actor, PermissionOperation.edit, PermissionResource.jrnl, facts))
                .thenReturn(false);
        BusinessException denied = BusinessException.forbidden();
        doThrow(denied).when(permissions)
                .require(actor, PermissionOperation.edit, PermissionResource.jrnl, facts);

        assertFalse(access.can(actor, owner, PermissionOperation.edit));
        assertSame(denied, assertThrows(BusinessException.class,
                () -> access.require(actor, owner, PermissionOperation.edit)));
    }

    @Test
    @DisplayName("日志写权限：只按所有者事实判定，不借用下级或关联身份")
    void journalRequireUsesOnlyOwnerFacts() {
        RolePermissionRepository repository = mock(RolePermissionRepository.class);
        UserFactsPort users = mock(UserFactsPort.class);
        when(repository.findActive(Role.EMPLOYEE, "view", "jrnl"))
                .thenReturn(Optional.of(OrganizationFixtures.config(Role.EMPLOYEE, "slf:view:jrnl")));
        JournalAccess access = new JournalAccess(
                new PermissionService(repository, authorization -> 0L, users), users);
        UserFact actor = new UserFact(7L, Role.EMPLOYEE);
        UserFact other = new UserFact(8L, Role.EMPLOYEE);

        access.require(actor, actor, PermissionOperation.view);

        BusinessException denied = assertThrows(BusinessException.class,
                () -> access.require(actor, other, PermissionOperation.view));
        assertEquals(403, denied.status());
        verify(users, never()).subordinateIds(actor.id());
    }

    @Test
    @DisplayName("日志范围：hie 带入下级集合，mng 为全量，stp 直接拒绝")
    void journalScopeMapsCriterionToRepositoryScope() {
        RolePermissionRepository repository = mock(RolePermissionRepository.class);
        UserFactsPort users = mock(UserFactsPort.class);
        JournalAccess access = new JournalAccess(
                new PermissionService(repository, authorization -> 0L, users), users);
        UserFact employee = new UserFact(7L, Role.EMPLOYEE);
        UserFact admin = new UserFact(1L, Role.ADMIN);
        UserFact founder = new UserFact(2L, Role.FOUNDER);

        when(repository.findActive(Role.EMPLOYEE, "view", "jrnl"))
                .thenReturn(Optional.of(OrganizationFixtures.config(Role.EMPLOYEE, "hie:view:jrnl")));
        when(users.subordinateIds(7L)).thenReturn(Set.of(8L, 9L));
        JournalRepository.Scope hierarchy = access.scope(employee);
        assertEquals(7L, hierarchy.actorId());
        assertFalse(hierarchy.all());
        assertEquals(Set.of(8L, 9L), hierarchy.visibleCreatorIds());

        when(repository.findActive(Role.ADMIN, "view", "jrnl"))
                .thenReturn(Optional.of(OrganizationFixtures.config(Role.ADMIN, "mng:view:jrnl")));
        JournalRepository.Scope management = access.scope(admin);
        assertTrue(management.all());
        assertTrue(management.visibleCreatorIds().isEmpty());

        when(repository.findActive(Role.FOUNDER, "view", "jrnl"))
                .thenReturn(Optional.empty());
        BusinessException denied = assertThrows(BusinessException.class, () -> access.scope(founder));
        assertEquals(403, denied.status());
    }

    @Test
    @DisplayName("评论分页：0 页码与 1/100 页大小是合法端点")
    void commentPaginationAcceptsBoundaryValues() {
        CommentService.pagination(0, 1);
        CommentService.pagination(0, 100);
        CommentService.pagination(99, 100);
    }

    @Test
    @DisplayName("评论分页：负页码、0 页大小和超过 100 都拒绝")
    void commentPaginationRejectsOutOfRangeValues() {
        for (int[] value : new int[][]{{-1, 20}, {0, 0}, {0, 101}}) {
            BusinessException failure = assertThrows(BusinessException.class,
                    () -> CommentService.pagination(value[0], value[1]));
            assertEquals(400, failure.status());
            assertTrue(failure.fields().containsKey("page"));
        }
    }

    @Test
    @DisplayName("标签分页：正常页、刚好末页与超出末页各自返回正确结束判据")
    void tagPageDistinguishesLastAndOutOfRange() {
        TagRepository repository = mock(TagRepository.class);
        TagService service = new TagService(repository, mock(TagTargetRepository.class),
                mock(TargetAccess.class));
        TagView first = new TagView(11L, "标签A", "#112233");
        TagView second = new TagView(12L, "标签B", "#445566");
        when(repository.count()).thenReturn(3L);
        when(repository.page(0, 2)).thenReturn(List.of(first, second));
        when(repository.page(2, 2)).thenReturn(List.of(second));

        PageResult<TagView> page0 = service.page(0, 2);
        assertEquals(List.of(first, second), page0.items());
        assertFalse(page0.last());

        PageResult<TagView> page1 = service.page(1, 2);
        assertEquals(List.of(second), page1.items());
        assertTrue(page1.last(), "offset+size 达到总量即末页");

        PageResult<TagView> page2 = service.page(2, 2);
        assertTrue(page2.items().isEmpty());
        assertTrue(page2.last());
        verify(repository, never()).page(4, 2);
    }

    @Test
    @DisplayName("标签分页：每页条数的合法边界与代表值")
    void tagPageAcceptsSizeBoundary() {
        TagRepository repository = mock(TagRepository.class);
        TagService service = new TagService(repository, mock(TagTargetRepository.class),
                mock(TargetAccess.class));
        TagView first = new TagView(11L, "标签A", "#112233");
        TagView second = new TagView(12L, "标签B", "#445566");
        when(repository.count()).thenReturn(2L);
        when(repository.page(0, 1)).thenReturn(List.of(first));
        when(repository.page(eq(0), intThat(size -> size >= 2))).thenReturn(List.of(first, second));

        for (int size : new int[]{1, 2, 50, 99, 100}) {
            var page = service.page(0, size);
            assertEquals(2, page.total());
            assertEquals(size == 1 ? List.of(first) : List.of(first, second), page.items());
            assertEquals(size != 1, page.last());
            verify(repository).page(0, size);
        }
    }

    @Test
    @DisplayName("标签分页：非法页码或页大小在查询前拒绝")
    void tagPageRejectsInvalidPagingBeforeCounting() {
        TagRepository repository = mock(TagRepository.class);
        TagService service = new TagService(repository, mock(TagTargetRepository.class),
                mock(TargetAccess.class));

        for (int[] value : new int[][]{{-1, 20}, {0, 0}, {0, 101}}) {
            BusinessException failure = assertThrows(BusinessException.class,
                    () -> service.page(value[0], value[1]));
            assertEquals(400, failure.status());
        }
        verifyNoInteractions(repository);
    }

    @Test
    @DisplayName("团队维护基准：管理员/创始人无条件，老总与团队长依赖目标，员工拒绝")
    void userTeamBaseAccessSeparatesRoles() {
        FakeActorFacts actors = new FakeActorFacts()
                .admin(1L).founder(2L).departmentHead(3L).teamLead(4L).employee(5L);
        UserTeamPermission permission = new UserTeamPermission(
                actors, FakePermissionCriteria.authoritativeMatrix(), new FakeOrganizationFacts());

        assertEquals(BaseAccess.UNCONDITIONAL, permission.baseAccess(1L));
        assertEquals(BaseAccess.UNCONDITIONAL, permission.baseAccess(2L));
        assertEquals(BaseAccess.TARGET_DEPENDENT, permission.baseAccess(3L));
        assertEquals(BaseAccess.TARGET_DEPENDENT, permission.baseAccess(4L));
        assertEquals(BaseAccess.DENIED, permission.baseAccess(5L));
        assertEquals(BaseAccess.DENIED, permission.baseAccess(99L), "未登记用户按员工处理");
    }

    @Test
    @DisplayName("团队维护基准：矩阵 stp 时管理员和创始人也必须被拒绝")
    void userTeamBaseAccessHonorsMatrixForAdmins() {
        FakeActorFacts actors = new FakeActorFacts().admin(1L).founder(2L);
        FakePermissionCriteria matrix = FakePermissionCriteria.authoritativeMatrix()
                .put(Role.ADMIN, PermissionOperation.edit, PermissionResource.team,
                        com.pandora.server.schema.PermissionCriterion.stp)
                .put(Role.FOUNDER, PermissionOperation.edit, PermissionResource.team,
                        com.pandora.server.schema.PermissionCriterion.stp);
        UserTeamPermission permission = new UserTeamPermission(
                actors, matrix, new FakeOrganizationFacts());

        assertEquals(BaseAccess.DENIED, permission.baseAccess(1L));
        assertEquals(BaseAccess.DENIED, permission.baseAccess(2L));
    }
}
