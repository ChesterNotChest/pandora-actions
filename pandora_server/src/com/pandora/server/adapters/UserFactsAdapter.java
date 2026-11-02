package com.pandora.server.adapters;

import com.pandora.server.ports.UserFactsPort;
import com.pandora.server.repositories.UserRepository;
import com.pandora.server.schema.AccountStatus;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.User;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import jakarta.persistence.EntityManager;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Component;

import java.util.HashSet;
import java.util.List;
import java.util.Optional;
import java.util.Set;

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

    /** 既有直接构造测试兼容；生产装配使用带 EntityManager 的构造器。 */
    @Deprecated
    public UserFactsAdapter(UserRepository users) {
        this(users, null);
    }

    @Autowired
    public UserFactsAdapter(UserRepository users, EntityManager entityManager) {
        this.users = users;
        this.entityManager = entityManager;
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
     * 返回锁前快照。
     */
    @Override
    public Optional<UserFact> findFresh(long id) {
        if (entityManager == null) {
            return find(id);
        }
        List<Object[]> rows = entityManager.createQuery(
                        "select u.id, u.position from User u "
                                + "where u.id = :id and u.status = :status", Object[].class)
                .setParameter("id", id)
                .setParameter("status", AccountStatus.ENABLED)
                .getResultList();
        if (rows.isEmpty()) {
            return Optional.empty();
        }
        Object[] row = rows.get(0);
        Object position = row[1];
        Position parsed = position instanceof Position value ? value
                : Position.ofLabel(String.valueOf(position));
        return Optional.of(new UserFact((Long) row[0], parsed.role()));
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
        Optional<UserFact> actor = findFresh(actorId);
        if (actor.isEmpty()) return Set.of();
        if (actor.get().role() == Role.ADMIN || actor.get().role() == Role.FOUNDER) {
            return idsWithRoles(Set.of(Role.DEPARTMENT_HEAD, Role.TEAM_LEAD, Role.EMPLOYEE));
        }
        if (entityManager == null) return Set.of();
        // 标量查询不保留负责人/归属缓存；两个范围均只包含当前有效组织、关系与在职人员。
        String query;
        List<Position> positions;
        switch (actor.get().role()) {
            case TEAM_LEAD -> {
                query = "select distinct u.id from User u, UserTeam r, Team t, Department d "
                        + "where r.userId = u.id and r.teamId = t.teamId and t.deptId = d.deptId "
                        + "and r.disabled = false and t.status = :active and d.status = :active "
                        + "and t.leaderId = :actor and u.status = :enabled and u.position in :positions";
                positions = List.of(Position.STAFF);
            }
            case DEPARTMENT_HEAD -> {
                query = "select distinct u.id from User u, UserDepartment r, Department d "
                        + "where r.userId = u.id and r.deptId = d.deptId "
                        + "and r.status = :active and d.status = :active and d.leaderId = :actor "
                        + "and u.status = :enabled and u.position in :positions";
                positions = List.of(Position.TEAM_LEAD, Position.STAFF);
            }
            default -> { return Set.of(); }
        }
        return Set.copyOf(entityManager.createQuery(query, Long.class)
                .setParameter("actor", actorId)
                .setParameter("active", com.pandora.server.schema.RecordStatus.ENABLED)
                .setParameter("enabled", AccountStatus.ENABLED)
                .setParameter("positions", positions).getResultList());
    }
}
