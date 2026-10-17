package com.pandora.server.services;

import com.pandora.server.schema.PermissionCriterion;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.schema.Role;
import org.springframework.stereotype.Component;

/**
 * 用户—团队关系的维护资格判定。
 *
 * <p>判定同时满足两条，缺一不可：
 * <ol>
 *   <li><b>权限矩阵的团队增改列</b>：准则从 {@code role_permission} 表读取，
 *       管理员/创始人/部门老总为完全放行，团队长为资源本身关联人（负责人），
 *       员工为拦截；</li>
 *   <li><b>组织维护边界</b>：部门老总只维护下属团队及团队负责人，
 *       <em>不</em>直接维护普通成员；团队长仅维护本人负责的团队。</li>
 * </ol>
 *
 * <p>矩阵的「完全放行」<b>不能</b>绕过组织边界：部门老总在矩阵上是完全放行，
 * 但直接维护普通成员一律拒绝 —— 这正是 {@code backend--team} 与
 * {@code backend--user-team} 同时禁止的那条越权。
 *
 * <p>把「谁是负责人」交给 {@link OrganizationFacts}，而不是在关系表里加负责人副本：
 * 负责人是团队记录的事实，成员关系不能替代它。
 *
 * <p>见 openspec/specs/backend--role-permission/spec.md 的权威矩阵与
 * openspec/specs/backend--user-team/spec.md 的「团队负责人维护本团队成员关系」。
 */
@Component
public class UserTeamPermission {

    private final TaskActorFacts actorFacts;
    private final PermissionCriteria criteria;
    private final OrganizationFacts organizationFacts;

    public UserTeamPermission(TaskActorFacts actorFacts,
                              PermissionCriteria criteria,
                              OrganizationFacts organizationFacts) {
        this.actorFacts = actorFacts;
        this.criteria = criteria;
        this.organizationFacts = organizationFacts;
    }

    /**
     * 操作者能否维护该团队的成员关系。
     *
     * <p>先在矩阵层取准则并解释：{@code mng} 直接放行，{@code crt} 只认负责人，
     * {@code stp} 拒绝。矩阵当前对团队增改只使用这三种准则；若将来出现
     * {@code hie}/{@code slf}，这里按「负责人本人」保守解释，不把成员关系当成
     * 团队负责人事实。
     *
     * <p>再叠加组织边界：即使矩阵完全放行，部门老总也不直接维护普通成员。
     */
    public boolean canMaintainMembers(long actorId, long teamId) {
        Role role = actorFacts.roleOf(actorId);

        // 规格把「管理员与创始人保留全局组织维护能力」写成职位保证，而不是矩阵格的
        // 副产品：矩阵该列被改成 stp 时，这两种职位仍应保留全局维护能力。
        if (role == Role.ADMIN || role == Role.FOUNDER) {
            return true;
        }

        PermissionCriterion criterion = criteria.criterion(
                role, PermissionOperation.edit, PermissionResource.team);

        boolean matrixAllows = switch (criterion) {
            case mng -> true;
            case crt, hie, slf -> organizationFacts.ownsTeam(teamId, actorId);
            case stp -> false;
        };
        if (!matrixAllows) {
            return false;
        }

        return switch (role) {
            // 部门老总的直接维护对象是下属团队及负责人，不是普通成员。
            case DEPARTMENT_HEAD -> false;
            // 团队长只维护本人负责的团队；同部门的其它团队同样不放行。
            case TEAM_LEAD -> organizationFacts.ownsTeam(teamId, actorId);
            case ADMIN, FOUNDER, EMPLOYEE -> false;
        };
    }
}
