package com.pandora.server.services;

import com.pandora.server.requests.BusinessException;
import com.pandora.server.requests.ErrorCode;
import com.pandora.server.repositories.RolePermissionRepository;
import com.pandora.server.schema.PermissionCriterion;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.schema.PositionName;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.RolePermission;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Component;

import java.util.List;

/**
 * {@link PermissionGate} 的临时实现：按 {@code role_permission} 的配置判定。
 *
 * <p>两条不变量：
 * <ol>
 *   <li>准则来自配置，不来自代码里的职位分支 —— 配置改了行为就改，不必改代码</li>
 *   <li>同一「职位 × 资源 × 操作」出现两个准则时判为配置错误并拒绝，
 *       <b>不按记录顺序取第一个</b>：顺序决定权限等于没有权限</li>
 * </ol>
 *
 * <p>配置缺失或形态不可解析时抛 {@code INTERNAL_ERROR}。选择拒绝而不是默认放行，
 * 是因为「配置坏了」和「有权」是两件事；选择显式报错而不是静默拒绝，是因为静默拒绝会
 * 让人以为权限被正确校验过。
 */
@Component
public class PermissionModule implements PermissionGate {

    private static final Logger log = LoggerFactory.getLogger(PermissionModule.class);

    private static final int SEGMENT_COUNT = 3;

    private final RolePermissionRepository rolePermissionRepository;

    private final UserFacts userFacts;

    public PermissionModule(RolePermissionRepository rolePermissionRepository, UserFacts userFacts) {
        this.rolePermissionRepository = rolePermissionRepository;
        this.userFacts = userFacts;
    }

    @Override
    public boolean allows(Operator operator,
                          PermissionResource resource,
                          PermissionOperation operation,
                          Integer resourceOwnerId) {
        PermissionCriterion criterion = resolve(operator.positionName(), resource, operation);
        return switch (criterion) {
            case MNG -> true;
            case STP -> false;
            case CRT -> resourceOwnerId != null && resourceOwnerId.equals(operator.userId());
            case SLF -> resourceOwnerId != null && resourceOwnerId.equals(operator.userId());
            case HIE -> isSelfOrSubordinate(operator, resourceOwnerId);
        };
    }

    /** 自己或下级；无下级时退化为「自己」。同级不算下级。 */
    private boolean isSelfOrSubordinate(Operator operator, Integer relatedUserId) {
        if (relatedUserId == null) {
            return false;
        }
        if (relatedUserId.equals(operator.userId())) {
            return true;
        }
        return userFacts.operatorOf(relatedUserId)
                .map(related -> operator.positionName().strictlyAbove(related.positionName()))
                .orElse(false);
    }

    /**
     * 解析该职位在某资源某操作上的放行准则。
     *
     * <p>按职位取回全部配置后逐条拆三段比对，而不是按权限实体名精确查询：
     * 实体名的前缀就是准则，先按名字查等于先假定答案。
     */
    private PermissionCriterion resolve(PositionName roleName, PermissionResource resource, PermissionOperation operation) {
        List<RolePermission> configs = rolePermissionRepository.findByRoleNameAndStatus(roleName, RecordStatus.ENABLED);
        PermissionCriterion found = null;
        for (RolePermission config : configs) {
            String entity = config.getPermissionEntity();
            String[] segments = entity == null ? new String[0] : entity.split(":");
            if (segments.length != SEGMENT_COUNT) {
                log.warn("权限配置形态不可解析，已跳过: role={} entity={}", roleName, entity);
                continue;
            }
            if (!segments[1].equalsIgnoreCase(operation.infix()) || !segments[2].equalsIgnoreCase(resource.suffix())) {
                continue;
            }
            PermissionCriterion criterion = PermissionCriterion.fromPrefix(segments[0]);
            if (criterion == null) {
                log.warn("权限配置前缀未知，已跳过: role={} entity={}", roleName, entity);
                continue;
            }
            if (found != null && found != criterion) {
                log.error("同一职位、资源与操作存在两个准则: role={} resource={} operation={} 已见={} 又见={}",
                        roleName, resource.suffix(), operation.infix(), found, criterion);
                throw new BusinessException(ErrorCode.INTERNAL_ERROR, "服务内部错误");
            }
            found = criterion;
        }
        if (found == null) {
            log.error("权限配置缺失: role={} resource={} operation={}", roleName, resource.suffix(), operation.infix());
            throw new BusinessException(ErrorCode.INTERNAL_ERROR, "服务内部错误");
        }
        return found;
    }
}
