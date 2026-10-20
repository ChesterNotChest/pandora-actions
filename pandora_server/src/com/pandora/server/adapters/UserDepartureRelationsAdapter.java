package com.pandora.server.adapters;

import com.pandora.server.ports.UserDepartureRelationsPort;
import com.pandora.server.repositories.DepartmentRepository;
import com.pandora.server.repositories.TeamRepository;
import com.pandora.server.repositories.UserDepartmentRepository;
import com.pandora.server.repositories.UserTeamRepository;
import com.pandora.server.schema.RecordStatus;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

import java.util.SortedSet;
import java.util.TreeSet;

/**
 * 离职级联清理的组织数据实现。
 *
 * <p>由用户离职用例在持有该用户行锁的同一写事务内调用：
 * <ol>
 *   <li>先按「部门标识升序」锁住所有相关用户—部门、负责部门、团队所属部门；</li>
 *   <li>再按「团队标识升序」锁住用户加入或负责的全部团队；</li>
 *   <li>最后清团队负责人、删有效团队成员、清部门负责人、停用部门成员关系。</li>
 * </ol>
 * 锁序与组织新增/任命路径一致（用户 → 部门 → 团队），不允许先锁部门再锁用户。
 *
 * <p>本类只使用离职内部命令所需的关系与负责人写入，不调用需要当前请求权限的
 * 成员移除服务，也不注入或暴露用户仓储。有效团队成员关系沿用既有物理删除语义；
 * 用户—部门关系沿用既有逻辑停用语义。重复调用幂等：再次执行会清理新遗留的
 * 有效关系，但不会复活已停用关系或改写历史失效团队行。
 */
@Component
public class UserDepartureRelationsAdapter implements UserDepartureRelationsPort {

    private final DepartmentRepository departments;
    private final TeamRepository teams;
    private final UserDepartmentRepository userDepartments;
    private final UserTeamRepository userTeams;

    public UserDepartureRelationsAdapter(DepartmentRepository departments,
                                         TeamRepository teams,
                                         UserDepartmentRepository userDepartments,
                                         UserTeamRepository userTeams) {
        this.departments = departments;
        this.teams = teams;
        this.userDepartments = userDepartments;
        this.userTeams = userTeams;
    }

    @Override
    @Transactional(propagation = Propagation.MANDATORY)
    public void cascadeDeparture(long userId) {
        if (userId <= 0) {
            throw new IllegalArgumentException("用户标识无效");
        }

        SortedSet<Integer> departmentIds = new TreeSet<>();
        SortedSet<Integer> teamIds = new TreeSet<>();

        departmentIds.addAll(userDepartments.findDeptIdsByUserIdAndStatus(userId, RecordStatus.ENABLED));
        departmentIds.addAll(departments.findDeptIdsByLeaderId(userId));
        departmentIds.addAll(userTeams.findActiveTeamDepartmentIdsByUserId(userId));

        teamIds.addAll(userTeams.findActiveTeamIdsByUserId(userId));
        teamIds.addAll(teams.findTeamIdsByLeaderId(userId));
        if (!teamIds.isEmpty()) {
            // 仅由团队成员/负责人关系反推到的部门也要先锁，保持部门先于团队。
            departmentIds.addAll(teams.findDeptIdsByTeamIdIn(teamIds));
        }

        for (Integer deptId : departmentIds) {
            departments.lockByDeptId(deptId);
        }
        for (Integer teamId : teamIds) {
            teams.lockByTeamId(teamId);
        }

        // 团队侧先处理，随后才是部门成员关系；锁已全部持有，顺序不影响锁序。
        // 只复用既有「按用户+团队删除有效行」窄接口，不新增按用户批量删除能力。
        teams.clearLeaderByLeaderId(userId);
        for (Integer teamId : teamIds) {
            userTeams.deleteActiveByUserIdAndTeamId(userId, teamId);
        }
        departments.clearLeaderByLeaderId(userId);
        userDepartments.disableActiveByUserId(
                userId, RecordStatus.ENABLED, RecordStatus.DISABLED);
    }
}
