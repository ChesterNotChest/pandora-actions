package com.pandora.server.services;

import com.pandora.server.services.OrganizationFacts.Position;
import org.springframework.stereotype.Component;

/**
 * 用户—团队关系的维护资格判定。
 *
 * <p>判定同时满足两条，缺一不可：
 * <ol>
 *   <li><b>权限矩阵的团队增改列</b>：管理员/创始人/部门老总为完全放行，
 *       团队长为资源本身关联人（负责人），员工为拦截；</li>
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

    private final OrganizationFacts facts;

    public UserTeamPermission(OrganizationFacts facts) {
        this.facts = facts;
    }

    /**
     * 操作者能否维护该团队的成员关系。
     *
     * <p>矩阵层的员工拦截与组织层的边界在同一个 switch 里表达：两种拒绝对调用方
     * 是同一个结果（`FORBIDDEN`），分成两层布尔值只会让调用方忘记合并。
     */
    public boolean canMaintainMembers(long actorId, long teamId) {
        return switch (facts.positionOf(actorId)) {
            case ADMIN -> true;
            // 部门老总的直接维护对象是下属团队及负责人，不是普通成员。
            case DEPARTMENT_HEAD -> false;
            // 团队长只维护本人负责的团队；同部门的其它团队同样不放行。
            case TEAM_LEAD -> facts.ownsTeam(teamId, actorId);
            case EMPLOYEE -> false;
        };
    }
}
