package com.pandora.server.services;

import com.pandora.server.repositories.RolePermissionRepository;
import com.pandora.server.schema.*;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
@Transactional(readOnly = true)
public class PermissionService {
    private final RolePermissionRepository repository;

    public PermissionService(RolePermissionRepository repository) {
        this.repository = repository;
    }

    public PermissionCriterion criterion(Role role, PermissionOperation operation, PermissionResource resource) {
        return repository.findActive(role, operation.name(), resource.name())
                .map(row -> PermissionRule.parse(row.getPermissionEntityName()).criterion())
                .orElse(PermissionCriterion.stp);
    }

    public void require(PermissionEvaluator.UserFact actor, PermissionOperation operation,
                        PermissionResource resource, PermissionEvaluator.ResourceFacts facts) {
        if (!PermissionEvaluator.allows(actor, criterion(actor.role(), operation, resource), facts)) {
            throw BusinessException.forbidden();
        }
    }

    /** 内部配置入口，不作为允许用户修改权威矩阵的 HTTP 接口。 */
    @Transactional
    public void configure(Role role, String entityName) {
        PermissionRule rule;
        try {
            rule = PermissionRule.parse(entityName);
        } catch (IllegalArgumentException ex) {
            throw BusinessException.invalid("permissionEntityName", "权限实体取值无效");
        }
        repository.insertIfAbsent(role.name(), rule.entityName(), rule.operation().name(), rule.resource().name());
        RolePermission existing = repository.findActive(role, rule.operation().name(), rule.resource().name())
                .orElseThrow(BusinessException::conflict);
        if (!existing.getPermissionEntityName().equals(rule.entityName())) {
            throw BusinessException.conflict();
        }
    }
}
