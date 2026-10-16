package com.pandora.server.services;

import com.pandora.server.repositories.JournalRepository;
import com.pandora.server.schema.*;
import org.springframework.stereotype.Component;
import java.util.*;

@Component
public class JournalAccess {
    private final PermissionService permissions;
    public JournalAccess(PermissionService permissions) { this.permissions = permissions; }
    public void require(User actor, User owner, PermissionOperation operation) {
        permissions.require(new PermissionEvaluator.UserFact(actor.getId(), actor.getRole()), operation,
                PermissionResource.jrnl, PermissionEvaluator.ResourceFacts.ownedBy(
                        new PermissionEvaluator.UserFact(owner.getId(), owner.getRole())));
    }
    public JournalRepository.Scope scope(User actor) {
        PermissionCriterion criterion = permissions.criterion(actor.getRole(), PermissionOperation.view, PermissionResource.jrnl);
        if (criterion == PermissionCriterion.stp) throw BusinessException.forbidden();
        Set<Role> lower = EnumSet.noneOf(Role.class);
        if (criterion == PermissionCriterion.hie) for (Role role : Role.values()) {
            if (PermissionEvaluator.strictlyHigher(actor.getRole(), role)) lower.add(role);
        }
        return new JournalRepository.Scope(actor.getId(), criterion == PermissionCriterion.mng, lower);
    }
}
