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
 *       员工为拦截；管理员与创始人也必须经过这一列，不保留写死的放行；</li>
 *   <li><b>组织维护范围</b>：部门老总只维护本人负责部门内的团队，团队长只维护
 *       本人负责的团队；组织范围只限定可操作对象，不替代矩阵。</li>
 * </ol>
 *
 * <p>矩阵先判定，组织范围再收紧。把「谁是负责人、谁负责哪个部门」交给
 * {@link OrganizationFacts}，而不是在关系表里加负责人副本：负责人是团队记录的事实，
 * 成员关系不能替代它。
 *
 * <p>见 openspec/specs/backend--role-permission/spec.md 的权威矩阵与
 * openspec/specs/backend--user-team/spec.md 的「团队成员关系按组织范围与团队增改权限维护」。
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

    /** 维护资格的基准类别：不读取目标团队即可判定。 */
    public enum BaseAccess {
        DENIED,
        UNCONDITIONAL,
        TARGET_DEPENDENT
    }

    /**
     * 目标无关的基准门槛：员工、矩阵 stp 直接拒绝；管理员/创始人且 mng 无条件；
     * 部门老总 mng 与团队长 crt 依赖团队/部门事实。
     */
    public BaseAccess baseAccess(long actorId) {
        Role role = actorFacts.roleOf(actorId);
        PermissionCriterion criterion = criteria.criterion(
                role, PermissionOperation.edit, PermissionResource.team);
        if (role == Role.EMPLOYEE || criterion == PermissionCriterion.stp) {
            return BaseAccess.DENIED;
        }
        if (criterion == PermissionCriterion.mng
                && (role == Role.ADMIN || role == Role.FOUNDER)) {
            return BaseAccess.UNCONDITIONAL;
        }
        if (criterion == PermissionCriterion.mng || criterion == PermissionCriterion.crt) {
            return BaseAccess.TARGET_DEPENDENT;
        }
        return BaseAccess.DENIED;
    }

    /**
     * 操作者能否维护该团队的成员关系。
     *
     * <p>先在矩阵层取准则并解释：{@code mng} 直接放行，{@code crt} 只认负责人，
     * {@code stp} 拒绝。矩阵当前对团队增改只使用这三种准则；若将来出现
     * {@code hie}/{@code slf}，这里按「负责人本人」保守解释，不把成员关系当成
     * 团队负责人事实。
     *
     * <p>矩阵放行后再叠加组织范围：管理员与创始人保留全局范围，部门老总限本人负责
     * 部门内的团队，团队长限本人负责团队；员工没有组织维护范围。
     */
    public boolean canMaintainMembers(long actorId, int teamId) {
        Role role = actorFacts.roleOf(actorId);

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
            case ADMIN, FOUNDER -> true;
            case DEPARTMENT_HEAD -> organizationFacts.leadsDepartmentOfTeam(teamId, actorId);
            // 团队长只维护本人负责的团队；同部门的其它团队同样不放行。
            case TEAM_LEAD -> organizationFacts.ownsTeam(teamId, actorId);
            case EMPLOYEE -> false;
        };
    }
}
