package com.pandora.server.services.UserModule;

import com.pandora.server.services.UserModule.UserFactsPort;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.schema.AccountStatus;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.User;
import com.pandora.server.services.RolePermissionModule.OrganizationHierarchy;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.TaskModule.TaskOrganizationFacts;
import jakarta.persistence.EntityManager;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Component;

import java.util.Collection;
import java.util.HashSet;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import com.pandora.server.services.JournalModule.JournalWriter;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;

/**
 * 用户模块向权限模块提供的事实：身份与职位。
 *
 * <p>权限矩阵按 {@code role_name} 判定，取值是 {@link Role}；
 * 用户表记录的职位是 {@link Position}（中文职位名，与数据库 {@code ENUM}
 * 一致）。两者的对应关系只在本类发生一次，<b>服务层不自己拼职位字符串</b>，
 * 否则矩阵的行名与用户表的取值会各说各话。
 *
 * <p>离职（{@code DISABLED}）的人员不再提供事实：他不再能执行受保护操作，
 * 上层的「这个人不存在」与「这个人已离职」对外同为不可见，避免用状态差异
 * 反推账号是否存在。
 */
@Component
public class UserFactsAdapter implements UserFactsPort {

    private final UserRepository users;

    private final EntityManager entityManager;

    /** 生产装配的组织树原语；手工构造的旧测试没有组织事实时安全拒绝下级集合。 */
    private final OrganizationHierarchy hierarchy;

    /** 既有直接构造测试兼容；生产装配使用带组织树原语的构造器。 */
    @Deprecated
    public UserFactsAdapter(UserRepository users) {
        this(users, null, null);
    }

    public UserFactsAdapter(UserRepository users, EntityManager entityManager) {
        this(users, entityManager, null);
    }

    @Autowired
    public UserFactsAdapter(UserRepository users, EntityManager entityManager,
                            OrganizationHierarchy hierarchy) {
        this.users = users;
        this.entityManager = entityManager;
        this.hierarchy = hierarchy;
    }

    @Override
    public Optional<UserFact> find(long id) {
        return users.findById(id)
                .filter(user -> user.getStatus() == AccountStatus.ENABLED)
                .map(UserFactsAdapter::fact);
    }

    /**
     * 标量投影当前读，绕过持久化上下文里可能仍存活的旧 User entity。
     *
     * <p>JournalWriter 在取得创建人用户锁后调用本方法复核创建人/操作者；不能用
     * 同一个 {@code UserRepository.findById} 的重复调用代替，因为一级缓存可能
     * 返回锁前快照。标量查询原语收拢在 {@code UserRepository.findFreshIdentity}。
     */
    @Override
    public Optional<UserFact> findFresh(long id) {
        if (entityManager == null) {
            return find(id);
        }
        return users.findFreshIdentity(id, AccountStatus.ENABLED)
                .map(row -> new UserFact(row.id(), row.position().role()));
    }

    @Override
    public Map<Long, UserFact> findFreshAll(Collection<Long> ids) {
        if (ids == null || ids.isEmpty()) {
            return Map.of();
        }
        if (entityManager == null) {
            Map<Long, UserFact> result = new java.util.LinkedHashMap<>();
            for (Long id : new java.util.LinkedHashSet<>(ids)) {
                if (id == null) continue;
                findFresh(id).ifPresent(fact -> result.put(id, fact));
            }
            return result;
        }
        Map<Long, UserFact> result = new java.util.LinkedHashMap<>();
        for (UserRepository.ScalarRecord row : users.findFreshScalars(ids, AccountStatus.ENABLED)) {
            result.put(row.id(), new UserFact(row.id(), row.position().role()));
        }
        return result;
    }

    @Override
    public Set<Long> idsWithRoles(Set<Role> roles) {
        if (roles == null || roles.isEmpty()) {
            return Set.of();
        }
        Set<Long> ids = new HashSet<>();
        for (Position position : Position.values()) {
            if (roles.contains(position.role())) {
                for (User user : users.findByPosition(position)) {
                    if (user.getStatus() == AccountStatus.ENABLED) {
                        ids.add(user.getId());
                    }
                }
            }
        }
        return ids;
    }

    private static UserFact fact(User user) {
        return new UserFact(user.getId(), user.getPosition().role());
    }

    @Override
    public Set<Long> subordinateIds(long actorId) {
        if (hierarchy == null) {
            // 没有组织事实时安全返回空集：不以根角色集合或职位枚举兜底。
            return Set.of();
        }
        // 一次有界快照（人员/部门/团队批量读）后在同一 OrganizationHierarchy 原语上
        // 展开集合，避免对每个无关人员逐人查库。
        TaskOrganizationFacts.Snapshot snapshot = hierarchy.snapshot();
        TaskOrganizationFacts.Person actor = snapshot.people().stream()
                .filter(person -> person.id() == actorId)
                .findFirst()
                .orElse(null);
        if (actor == null || !actor.active()) {
            return Set.of();
        }
        OrganizationHierarchy snapshotHierarchy = OrganizationHierarchy.fromSnapshot(snapshot);
        if (!snapshotHierarchy.personAnchorHit(actorId, actorId)
                && !snapshotHierarchy.activeRoot(actorId)) {
            return Set.of();
        }
        Set<Long> ids = new LinkedHashSet<>();
        for (TaskOrganizationFacts.Person person : snapshot.people()) {
            if (person.active()
                    && person.id() != actorId
                    && snapshotHierarchy.personAnchorHit(person.id(), actorId)) {
                ids.add(person.id());
            }
        }
        return Set.copyOf(ids);
    }

    @Override
    public boolean isAncestorOrSelf(long anchorUserId, long viewerUserId) {
        // 本人与祖先必须都通过同一有效节点原语；这里不再用 find(viewer) 直接放行本人。
        return hierarchy != null && hierarchy.personAnchorHit(anchorUserId, viewerUserId);
    }
}
