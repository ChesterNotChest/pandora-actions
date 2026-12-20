package com.pandora.server.services;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.RolePermissionModule.PermissionRule;
import com.pandora.server.services.UserModule.CurrentActorPort;
import com.pandora.server.services.UserModule.UserFactsPort;
import com.pandora.server.services.shared.BusinessException;




import com.pandora.server.repositories.RolePermissionRepository.RolePermissionRepository;
import com.pandora.server.schema.*;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.function.BiPredicate;

@Service
@Transactional(readOnly = true)
public class PermissionService {
    @org.springframework.beans.factory.annotation.Autowired
    private com.pandora.server.services.shared.ConditionalReadRevisions revisions;
    private final RolePermissionRepository repository;
    private final CurrentActorPort actors;
    private final UserFactsPort users;

    public PermissionService(RolePermissionRepository repository, CurrentActorPort actors, UserFactsPort users) {
        this.repository = repository; this.actors = actors; this.users = users;
    }

    public PermissionEvaluator.UserFact currentActor(String authorization) {
        long id = actors.authenticatedId(authorization);
        return users.find(id).orElseThrow(() ->
                new BusinessException("UNAUTHENTICATED",401,"身份验证失败，请重新登录"));
    }

    public PermissionCriterion criterion(Role role, PermissionOperation operation, PermissionResource resource) {
        return repository.findActive(role, operation.name(), resource.name())
                .map(row -> PermissionRule.parse(row.getPermissionEntityName()).criterion())
                .orElse(PermissionCriterion.stp);
    }

    public void require(PermissionEvaluator.UserFact actor, PermissionOperation operation,
                        PermissionResource resource, PermissionEvaluator.ResourceFacts facts) {
        if (!can(actor, operation, resource, facts)) {
            throw BusinessException.forbidden();
        }
    }

    public boolean can(PermissionEvaluator.UserFact actor, PermissionOperation operation,
                       PermissionResource resource, PermissionEvaluator.ResourceFacts facts) {
        return can(actor, criterion(actor.role(), operation, resource), facts);
    }

    public boolean can(PermissionEvaluator.UserFact actor, PermissionCriterion criterion,
                       PermissionEvaluator.ResourceFacts facts) {
        return can(actor, criterion, facts,
                (viewerId, anchorId) -> users.isAncestorOrSelf(anchorId, viewerId));
    }

    public boolean can(PermissionEvaluator.UserFact actor, PermissionCriterion criterion,
                       PermissionEvaluator.ResourceFacts facts,
                       BiPredicate<Long, Long> anchorHit) {
        if (criterion == PermissionCriterion.hie) {
            // 人员锚点自身及上级统一由当前有效组织节点判定；没有树事实时安全拒绝，
            // 不再先按身份放行本人，也不以 subordinateIds 的空集替生产有效性判定。
            return PermissionEvaluator.allows(actor, criterion, facts, anchorHit);
        }
        return PermissionEvaluator.allows(actor, criterion, facts);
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
        int inserted = repository.insertIfAbsent(role.name(), rule.entityName(), rule.operation().name(), rule.resource().name());
        if (inserted > 0 && revisions != null) revisions.mark(com.pandora.server.services.shared.ConditionalReadRevisions.Scope.AUTHORIZATION);
        RolePermission existing = repository.findActive(role, rule.operation().name(), rule.resource().name())
                .orElseThrow(BusinessException::conflict);
        if (!existing.getPermissionEntityName().equals(rule.entityName())) {
            throw BusinessException.conflict();
        }
    }
}
