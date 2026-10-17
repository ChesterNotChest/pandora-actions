package com.pandora.server.services;

import com.pandora.server.ports.UserFactsPort;
import com.pandora.server.schema.Role;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import org.springframework.stereotype.Component;

import java.util.EnumSet;
import java.util.List;
import java.util.Optional;
import java.util.Set;

/**
 * {@link TaskActorFacts} 的生产实现：职位与账号集合来自用户模块的共享事实。
 *
 * <p>本类不保存任何「用户标识 → 职位」配置，也不读取请求头。身份由
 * {@code CurrentActorPort} 与 {@code PermissionService} 解析；这里只把
 * {@link UserFactsPort} 给出的 {@link UserFact} 翻译成任务模块需要的层级与账号事实。
 * 认不出来的用户按员工处理 —— 认不出来的人不应比员工更宽。
 *
 * <p>「是否存在可用审核人」按<b>未离职账号</b>计数：{@link UserFactsPort} 只返回
 * 有效用户，因此已停用或已离职的上级不会被算作可审核。该判据与规格
 * 「没有可用的严格上级账号」一致，具体口径见 {@code QUESTIONS.md}。
 *
 * <p>层级与 {@link PermissionEvaluator#strictlyHigher(Role, Role)} 同源：
 * 管理员与创始人同级，二者之上没有更高层；员工之下没有更低层。
 *
 * <p>见 openspec/specs/backend--task/spec.md 与
 * openspec/specs/backend--role-permission/spec.md。
 */
@Component
public class UserTaskActorFacts implements TaskActorFacts {

    private final UserFactsPort users;

    public UserTaskActorFacts(UserFactsPort users) {
        this.users = users;
    }

    @Override
    public Role roleOf(long userId) {
        return users.find(userId).map(UserFact::role).orElse(Role.EMPLOYEE);
    }

    @Override
    public Optional<UserFact> findUserFact(long userId) {
        return users.find(userId);
    }

    @Override
    public int levelOf(long userId) {
        return switch (roleOf(userId)) {
            case ADMIN, FOUNDER -> LEVEL_ADMIN;
            case DEPARTMENT_HEAD -> LEVEL_DEPARTMENT_HEAD;
            case TEAM_LEAD -> LEVEL_TEAM_LEAD;
            case EMPLOYEE -> LEVEL_EMPLOYEE;
        };
    }

    @Override
    public boolean isStrictlyHigher(long actorUserId, long otherUserId) {
        return PermissionEvaluator.strictlyHigher(roleOf(actorUserId), roleOf(otherUserId));
    }

    @Override
    public boolean existsAccountStrictlyHigherThan(long userId) {
        Set<Role> higherRoles = rolesStrictlyHigherThan(levelOf(userId));
        if (higherRoles.isEmpty()) {
            return false;
        }
        // 查询只返回有效（未离职）账号；禁用账号不能充当审核人。
        return !users.idsWithRoles(higherRoles).isEmpty();
    }

    @Override
    public List<Long> userIdsStrictlyBelow(long userId) {
        Set<Role> lowerRoles = rolesStrictlyBelow(levelOf(userId));
        if (lowerRoles.isEmpty()) {
            return List.of();
        }
        return users.idsWithRoles(lowerRoles).stream().sorted().toList();
    }

    private static Set<Role> rolesStrictlyHigherThan(int level) {
        return switch (level) {
            case LEVEL_EMPLOYEE -> EnumSet.of(
                    Role.TEAM_LEAD, Role.DEPARTMENT_HEAD, Role.ADMIN, Role.FOUNDER);
            case LEVEL_TEAM_LEAD -> EnumSet.of(
                    Role.DEPARTMENT_HEAD, Role.ADMIN, Role.FOUNDER);
            case LEVEL_DEPARTMENT_HEAD -> EnumSet.of(Role.ADMIN, Role.FOUNDER);
            // 管理员与创始人同级，之上没有更高级职位。
            case LEVEL_ADMIN -> EnumSet.noneOf(Role.class);
            default -> EnumSet.noneOf(Role.class);
        };
    }

    private static Set<Role> rolesStrictlyBelow(int level) {
        return switch (level) {
            case LEVEL_ADMIN -> EnumSet.of(
                    Role.DEPARTMENT_HEAD, Role.TEAM_LEAD, Role.EMPLOYEE);
            case LEVEL_DEPARTMENT_HEAD -> EnumSet.of(Role.TEAM_LEAD, Role.EMPLOYEE);
            case LEVEL_TEAM_LEAD -> EnumSet.of(Role.EMPLOYEE);
            case LEVEL_EMPLOYEE -> EnumSet.noneOf(Role.class);
            default -> EnumSet.noneOf(Role.class);
        };
    }
}
