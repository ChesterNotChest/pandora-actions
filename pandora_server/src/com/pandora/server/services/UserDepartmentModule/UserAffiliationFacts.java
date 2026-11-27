package com.pandora.server.services.UserDepartmentModule;

import com.pandora.server.requests.DepartmentSummary;
import com.pandora.server.requests.TeamSummary;
import com.pandora.server.schema.Position;

import java.util.List;

/**
 * 用户详情与职位变更所需的组织归属窄只读事实。
 *
 * <p><b>归属 {@code backend--user} 的读取合同，实现由组织/关系模块提供。</b>
 * 用户模块只消费本接口，不直接读部门、团队或两张关系表，也不复制组织层级规则。
 *
 * <p>本接口只回答两类问题：
 * <ul>
 *   <li>该用户当前有效的部门/团队<strong>成员归属</strong>，用于用户详情只读投影；</li>
 *   <li>若把该用户改为某个职位，普通成员是否仍在上限内，以及负责人是否精确匹配。</li>
 * </ul>
 *
 * <p>“有效”指关系本身启用，且关系指向的部门/团队仍启用。负责人关系不自动计为
 * 成员归属：{@link Affiliations#departments()} 与 {@link Affiliations#teams()} 只含
 * 成员关系；负责人标识单独用于职位兼容性判定。负责人可为空，且同一用户可负责多个
 * 组织；负责人不能被普通成员上限替代。
 */
public interface UserAffiliationFacts {

    /** 读取该用户的有效归属与负责人事实；无任何归属时返回空快照，不返回 {@code null}。 */
    Affiliations find(long userId);

    /**
     * 判断把该用户改为给定职位后，其普通成员是否仍在上限内，且所有现任负责人是否精确匹配。
     *
     * <p>普通成员按部门/团队各自上限；部门负责人必须恰好是部门老总，团队负责人必须
     * 恰好是团队长。负责人为空不限制，负责人不能被成员上限替代。规则由组织模块解释，
     * 用户模块不重复实现。无任何有效关系时恒为 {@code true}。
     */
    boolean fitsPosition(long userId, Position position);

    /**
     * 一次读取的只读快照。
     *
     * @param departments        有效部门成员归属，按部门标识升序
     * @param teams              有效团队归属，按团队标识升序；团队条目含所属部门标识
     * @param ledDepartmentIds   该用户负责的有效部门标识，按部门标识升序
     * @param ledTeamIds         该用户负责的有效团队标识，按团队标识升序
     */
    record Affiliations(
            List<DepartmentSummary> departments,
            List<TeamSummary> teams,
            List<Integer> ledDepartmentIds,
            List<Integer> ledTeamIds
    ) {

        public Affiliations {
            departments = departments == null ? List.of() : List.copyOf(departments);
            teams = teams == null ? List.of() : List.copyOf(teams);
            ledDepartmentIds = ledDepartmentIds == null ? List.of() : List.copyOf(ledDepartmentIds);
            ledTeamIds = ledTeamIds == null ? List.of() : List.copyOf(ledTeamIds);
        }

        /** 无任何有效部门/团队归属或负责人事实。 */
        public static Affiliations empty() {
            return new Affiliations(List.of(), List.of(), List.of(), List.of());
        }

        /** 是否存在有效部门成员或部门负责人关系。 */
        public boolean hasDepartmentRelation() {
            return !departments.isEmpty() || !ledDepartmentIds.isEmpty();
        }

        /** 是否存在有效团队成员或团队负责人关系。 */
        public boolean hasTeamRelation() {
            return !teams.isEmpty() || !ledTeamIds.isEmpty();
        }
    }
}
