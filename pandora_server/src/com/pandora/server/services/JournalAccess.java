package com.pandora.server.services;

import com.pandora.server.ports.UserFactsPort;
import com.pandora.server.repositories.JournalRepository;
import com.pandora.server.schema.*;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import org.springframework.stereotype.Component;
import java.util.*;
import java.time.LocalDate;

@Component
public class JournalAccess {
    private final PermissionService permissions;
    private final UserFactsPort users;
    public JournalAccess(PermissionService permissions, UserFactsPort users) {
        this.permissions = permissions; this.users = users;
    }
    public void require(UserFact actor, UserFact owner, PermissionOperation operation) {
        permissions.require(actor, operation, PermissionResource.jrnl,
                PermissionEvaluator.ResourceFacts.ownedBy(owner));
    }
    public boolean can(UserFact actor, UserFact owner, PermissionOperation operation) {
        return PermissionEvaluator.allows(actor,
                permissions.criterion(actor.role(), operation, PermissionResource.jrnl),
                PermissionEvaluator.ResourceFacts.ownedBy(owner));
    }
    /** 日志的可编辑窗口：新建后 24 小时内，与业务日期、是否补写无关。 */
    public static final java.time.Duration EDIT_WINDOW = java.time.Duration.ofHours(24);

    /**
     * 日志正文、引用与普通标签的唯一写窗口：`当前 - 新建 < 24 小时`。
     * 直接做时间戳减法，不按业务日判断；补写创建的日志同样有这一天窗口。
     */
    public static boolean isEditable(java.time.Instant createdAt, java.time.Instant now) {
        if (createdAt == null || now == null) return false;
        return java.time.Duration.between(createdAt, now).compareTo(EDIT_WINDOW) < 0;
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
        Set<Role> lower = EnumSet.noneOf(Role.class);
        if (criterion == PermissionCriterion.hie) for (Role role : Role.values()) {
            if (PermissionEvaluator.strictlyHigher(actor.role(), role)) lower.add(role);
        }
        Set<Long> visible = lower.isEmpty() ? Set.of() : users.idsWithRoles(lower);
        return new JournalRepository.Scope(actor.id(), criterion == PermissionCriterion.mng, visible);
    }
}
