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
    /** 正文与标签共用同一业务日期窗口：今天及之前两天。 */
    public static boolean withinEditWindow(LocalDate date, LocalDate today) {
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
