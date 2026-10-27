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
    /**
     * 日志正文、引用与普通标签的唯一写窗口：目标业务日就是当前业务日。
     */
    public static boolean isToday(LocalDate date, LocalDate today) {
        return date != null && date.equals(today);
    }
    /**
     * 补写窗口：缺少日志时允许创建 D、D-1、D-2；不授予 D-1/D-2 已有日志的编辑权。
     */
    public static boolean withinBackfillWindow(LocalDate date, LocalDate today) {
        return date != null && !date.isAfter(today) && !date.isBefore(today.minusDays(2));
    }
    /**
     * 兼容旧调用名，语义已收紧为“仅今天可编辑”；新代码应使用 {@link #isToday}。
     */
    @Deprecated
    public static boolean withinEditWindow(LocalDate date, LocalDate today) {
        return isToday(date, today);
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
