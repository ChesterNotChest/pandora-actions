package com.pandora.server.services.JournalModule;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.shared.BusinessException;

import com.pandora.server.services.*;


import com.pandora.server.services.UserModule.UserFactsPort;
import com.pandora.server.services.RolePermissionModule.OrganizationHierarchy;
import com.pandora.server.services.TaskModule.TaskOrganizationFacts;
import com.pandora.server.repositories.JournalRepository.JournalRepository;
import com.pandora.server.schema.*;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Component;
import java.util.*;
import java.time.LocalDate;

@Component
public class JournalAccess {
    private final PermissionService permissions;
    private final UserFactsPort users;
    private final JournalRepository journals;
    private final OrganizationHierarchy hierarchy;

    public JournalAccess(PermissionService permissions, UserFactsPort users) {
        this(permissions, users, null, null);
    }

    @Autowired
    public JournalAccess(PermissionService permissions, UserFactsPort users,
                         JournalRepository journals, OrganizationHierarchy hierarchy) {
        this.permissions = permissions;
        this.users = users;
        this.journals = journals;
        this.hierarchy = hierarchy;
    }
    public void require(UserFact actor, UserFact owner, PermissionOperation operation) {
        permissions.require(actor, operation, PermissionResource.jrnl,
                PermissionEvaluator.ResourceFacts.ownedBy(owner));
    }
    public boolean can(UserFact actor, UserFact owner, PermissionOperation operation) {
        return permissions.can(actor, operation, PermissionResource.jrnl,
                PermissionEvaluator.ResourceFacts.ownedBy(owner));
    }
    /** 日志的可编辑窗口：新建后 24 小时内，与业务日期、是否补写无关。 */
    public static final java.time.Duration EDIT_WINDOW = java.time.Duration.ofHours(24);

    /**
     * 日志正文、引用与普通标签的唯一写窗口：`0 ≤ 当前 - 新建 < 24 小时`。
     * 直接做时间戳减法，不按业务日判断；补写创建的日志同样有这一天窗口。
     * 下界 0 用于把「创建时刻晚于当前瞬时」的行（直接 SQL 写入未来业务日）判为窗口外。
     */
    public static boolean isEditable(java.time.Instant createdAt, java.time.Instant now) {
        if (createdAt == null || now == null) return false;
        java.time.Duration elapsed = java.time.Duration.between(createdAt, now);
        return !elapsed.isNegative() && elapsed.compareTo(EDIT_WINDOW) < 0;
    }

    /**
     * 业务日是否就是当前业务日；仅用于区分审计动作（创建 / 补写），不再决定可编辑性。
     */
    public static boolean isToday(LocalDate date, LocalDate today) {
        return date != null && date.equals(today);
    }
    /**
     * 创建窗口：缺少日志时允许创建 D、D-1、D-2；不授予已有日志的编辑权。
     */
    public static boolean withinBackfillWindow(LocalDate date, LocalDate today) {
        return date != null && !date.isAfter(today) && !date.isBefore(today.minusDays(2));
    }
    public JournalRepository.Scope scope(UserFact actor) {
        PermissionCriterion criterion = permissions.criterion(actor.role(), PermissionOperation.view, PermissionResource.jrnl);
        if (criterion == PermissionCriterion.stp) throw BusinessException.forbidden();
        Set<Long> visible = criterion == PermissionCriterion.hie ? users.subordinateIds(actor.id()) : Set.of();
        return new JournalRepository.Scope(actor.id(), criterion == PermissionCriterion.mng, visible);
    }

    public record JournalViewBatch(Map<Long, Boolean> visibility, Map<Long, Journal> journals) {
        public JournalViewBatch {
            visibility = Map.copyOf(visibility);
            journals = Map.copyOf(journals);
        }

        public boolean canView(long journalId) {
            return Boolean.TRUE.equals(visibility.get(journalId));
        }

        public Optional<Journal> journal(long journalId) {
            return Optional.ofNullable(journals.get(journalId));
        }
    }

    public JournalViewBatch viewBatch(UserFact actor, Collection<Long> journalIds,
                                      TaskOrganizationFacts.Snapshot snapshotOrNull) {
        if (journalIds == null || journalIds.isEmpty()) {
            return new JournalViewBatch(Map.of(), Map.of());
        }
        if (actor == null) {
            Map<Long, Boolean> visibility = new LinkedHashMap<>();
            for (Long id : journalIds) if (id != null) visibility.put(id, false);
            return new JournalViewBatch(visibility, Map.of());
        }
        if (journals == null) {
            throw new IllegalStateException("JournalRepository is required for batch journal view");
        }
        List<Journal> rows = journals.findAllByIdIn(journalIds);
        Map<Long, Journal> journalMap = new LinkedHashMap<>();
        for (Journal journal : rows) {
            journalMap.put(journal.getId(), journal);
        }
        Set<Long> creatorIds = new LinkedHashSet<>();
        for (Journal journal : rows) {
            creatorIds.add(journal.getCreatorId());
        }
        Map<Long, UserFact> owners = users.findFreshAll(creatorIds);
        PermissionCriterion criterion = permissions.criterion(
                actor.role(), PermissionOperation.view, PermissionResource.jrnl);
        OrganizationHierarchy viewHierarchy = snapshotOrNull != null
                ? OrganizationHierarchy.fromSnapshot(snapshotOrNull) : hierarchy;
        java.util.function.BiPredicate<Long, Long> anchorHit = (viewerId, anchorId) ->
                viewHierarchy != null
                        ? viewHierarchy.personAnchorHit(anchorId, viewerId)
                        : users.isAncestorOrSelf(anchorId, viewerId);
        Map<Long, Boolean> visibility = new LinkedHashMap<>();
        for (Long journalId : journalIds) {
            if (journalId == null) continue;
            Journal journal = journalMap.get(journalId);
            UserFact owner = journal == null ? null : owners.get(journal.getCreatorId());
            boolean visible = journal != null && !journal.isDisabled() && owner != null
                    && permissions.can(actor, criterion,
                    PermissionEvaluator.ResourceFacts.ownedBy(owner), anchorHit);
            visibility.put(journalId, visible);
        }
        return new JournalViewBatch(visibility, journalMap);
    }
}
