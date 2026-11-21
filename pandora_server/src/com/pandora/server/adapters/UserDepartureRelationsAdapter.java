package com.pandora.server.adapters;

import com.pandora.server.ports.UserDepartureRelationsPort;
import com.pandora.server.repositories.DepartmentRepository;
import com.pandora.server.repositories.TaskUserRepository;
import com.pandora.server.repositories.TeamRepository;
import com.pandora.server.repositories.UserDepartmentRepository;
import com.pandora.server.repositories.UserTeamRepository;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.services.NotificationDeliveryCorrectionService;
import com.pandora.server.services.RelationLifecycleService;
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
 *   <li>最后清团队负责人、停用有效团队成员与任务关系、清部门负责人、停用部门成员关系。</li>
 * </ol>
 * 锁序与组织新增/任命路径一致（用户 → 部门 → 团队），不允许先锁部门再锁用户。
 *
 * <p>本类只使用离职内部命令所需的关系与负责人写入，不调用需要当前请求权限的
 * 成员移除服务，也不注入或暴露用户仓储。端点停用的自动级联统一复用
 * {@code disabled}，与手动移除 {@code user_team} 的物理删除语义区分；重复调用幂等：
 * 再次执行会清理新遗留的有效关系，但不会复活已停用关系或改写历史失效团队行。
 */
@Component
public class UserDepartureRelationsAdapter implements UserDepartureRelationsPort {

    private final DepartmentRepository departments;
    private final TeamRepository teams;
    private final UserDepartmentRepository userDepartments;
    private final UserTeamRepository userTeams;
    private final TaskUserRepository taskUsers;
    private final RelationLifecycleService relationLifecycle;
    private final NotificationDeliveryCorrectionService notifications;

    public UserDepartureRelationsAdapter(DepartmentRepository departments,
                                         TeamRepository teams,
                                         UserDepartmentRepository userDepartments,
                                         UserTeamRepository userTeams,
                                         TaskUserRepository taskUsers,
                                         RelationLifecycleService relationLifecycle,
                                         NotificationDeliveryCorrectionService notifications) {
        this.departments = departments;
        this.teams = teams;
        this.userDepartments = userDepartments;
        this.userTeams = userTeams;
        this.taskUsers = taskUsers;
        this.relationLifecycle = relationLifecycle;
        this.notifications = notifications;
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
        // 端点停用的自动级联统一置 disabled，保留关系行；手动移除才物理删除。
        teams.clearLeaderByLeaderId(userId);
        userTeams.disableActiveByUserId(userId);
        taskUsers.disableActiveByUserId(userId);
        departments.clearLeaderByLeaderId(userId);
        userDepartments.disableActiveByUserId(
                userId, RecordStatus.ENABLED, RecordStatus.DISABLED);
        // 修正编排末位：关系失效完成后刷新通知收件（幂等，只翻转收件有效标记）。
        notifications.refreshForUser(userId);
    }

    @Override
    @Transactional(propagation = Propagation.MANDATORY)
    public void reconcileViewRelationsAfterPositionChange(long userId) {
        relationLifecycle.reconcileUserViewRelations(userId);
    }
}
