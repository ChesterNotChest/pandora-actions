package com.pandora.server.services.UserModule;

import com.pandora.server.schema.Role;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import java.util.*;
import com.pandora.server.services.RolePermissionModule.OrganizationHierarchy;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;

/** 用户模块只需提供权限判断需要的身份和角色事实。 */
public interface UserFactsPort {
    Optional<UserFact> find(long id);

    /**
     * 绕过持久化上下文一级缓存，读取当前已提交的用户事实。
     *
     * <p>生产实现用标量投影做当前读；内存测试实现可退化为 {@link #find(long)}。
     * 用于“已取得用户行锁后复核创建人/操作者是否仍有效”的路径。
     */
    default Optional<UserFact> findFresh(long id) {
        return find(id);
    }

    /** 批量当前读；内存测试实现逐条退化为 {@link #find(long)}。 */
    default Map<Long, UserFact> findFreshAll(Collection<Long> ids) {
        if (ids == null || ids.isEmpty()) {
            return Map.of();
        }
        Map<Long, UserFact> result = new LinkedHashMap<>();
        for (Long id : new LinkedHashSet<>(ids)) {
            if (id == null) continue;
            findFresh(id).ifPresent(fact -> result.put(id, fact));
        }
        return result;
    }

    Set<Long> idsWithRoles(Set<Role> roles);

    /**
     * 当前有效下级；没有组织事实时安全返回空集。
     *
     * <p>实现必须来自当前单值组织树，不能按职位枚举或根角色集合猜测范围。
     * 单项命中与集合范围由同一实现/事实导出。
     */
    default Set<Long> subordinateIds(long actorId) {
        return Set.of();
    }

    /**
     * {@code viewerUserId} 是否为 {@code anchorUserId} 本人或其当前有效祖先。
     *
     * <p>方向固定为“viewer 命中 anchor 自身/向上路径”，与
     * {@link com.pandora.server.services.RolePermissionModule.OrganizationHierarchy#personAnchorHit(long, long)}
     * 的 {@code (anchorUserId, viewerUserId)} 参数顺序一致。包含“本人”，但本人也必须
     * 通过同一有效归属原语：生产实现复用
     * {@link com.pandora.server.services.RolePermissionModule.OrganizationHierarchy}，不在这里用
     * {@code find(viewer).isPresent()} 或职位值绕过部门/团队有效性。没有树事实时
     * 只按下方默认安全拒绝；本人不是默认可放行路径。
     */
    default boolean isAncestorOrSelf(long anchorUserId, long viewerUserId) {
        return subordinateIds(viewerUserId).contains(anchorUserId);
    }

    default boolean isSubordinate(long actorId, long targetId) {
        return actorId != targetId && subordinateIds(actorId).contains(targetId);
    }
}
