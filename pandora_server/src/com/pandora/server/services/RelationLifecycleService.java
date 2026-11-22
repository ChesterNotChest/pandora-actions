package com.pandora.server.services;

import com.pandora.server.repositories.DepartmentRepository;
import com.pandora.server.repositories.TaskRepository;
import com.pandora.server.repositories.TaskUserRepository;
import com.pandora.server.repositories.TeamRepository;
import com.pandora.server.repositories.UserTeamRepository;
import com.pandora.server.schema.Department;
import com.pandora.server.schema.PermissionCriterion;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskUser;
import com.pandora.server.schema.Team;
import com.pandora.server.schema.UserTeam;
import com.pandora.server.services.PermissionEvaluator.ResourceFacts;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

import java.util.LinkedHashSet;
import java.util.List;
import java.util.Optional;
import java.util.Set;

/**
 * 关系生命周期的统一协调点。
 *
 * <p>本类只做一件事：当任务、团队、部门或用户的事实发生变化，使既有关系不再指向
 * 可见对象时，<b>在同一写入事务里把关系置为失效</b>，而不是只在读取时过滤。任务关系
 * 失效时同时清空 {@code displayOrder}，释放个人十大任务的顺序槽。
 *
 * <p>边界：
 * <ul>
 *   <li>手动移除 {@code user_team} 仍是物理删除，不存在返回 {@code NOT_FOUND}；
 *       本类的级联失效只写 {@code disabled=true}，两者不混用。</li>
 *   <li>判定查看资格使用当前 {@link PermissionCriteria} 与 {@link TaskPermission}，
 *       不把组织维护范围、负责人身份或成员维护资格当作查看范围。</li>
 *   <li>失效后权限恢复不会自动复活关系；显式重新关联仍走既有 upsert/整组替换。</li>
 *   <li>本类的方法要求调用方已开启写事务并持有相应生命周期锁；不允许从只读事务
 *       调用，也不以“读时过滤”代替写入。</li>
 * </ul>
 */
@Service
public class RelationLifecycleService {

    private final TaskUserRepository taskUsers;

    private final UserTeamRepository userTeams;

    private final TaskRepository tasks;

    private final TeamRepository teams;

    private final DepartmentRepository departments;

    private final TaskPermission taskPermission;

    private final PermissionCriteria criteria;

    private final TaskActorFacts actorFacts;

    /** 修正编排统一端口（D8）：本类只做关系失效事实，通知刷新经端口编排。 */
    private final com.pandora.server.ports.OrganizationFactCorrection factCorrection;

    public RelationLifecycleService(TaskUserRepository taskUsers,
                                    UserTeamRepository userTeams,
                                    TaskRepository tasks,
                                    TeamRepository teams,
                                    DepartmentRepository departments,
                                    TaskPermission taskPermission,
                                    PermissionCriteria criteria,
                                    TaskActorFacts actorFacts,
                                    com.pandora.server.ports.OrganizationFactCorrection factCorrection) {
        this.taskUsers = taskUsers;
        this.userTeams = userTeams;
        this.tasks = tasks;
        this.teams = teams;
        this.departments = departments;
        this.taskPermission = taskPermission;
        this.criteria = criteria;
        this.actorFacts = actorFacts;
        this.factCorrection = factCorrection;
    }

    /** 任务逻辑删除：同事务失效全部有效关联并释放展示顺序。 */
    @Transactional(propagation = Propagation.MANDATORY)
    public int disableTaskRelationsForTask(long taskId) {
        return taskUsers.disableActiveByTaskId(taskId);
    }

    /** 用户离职或失去有效身份：同事务失效其全部有效任务关系。 */
    @Transactional(propagation = Propagation.MANDATORY)
    public int disableTaskRelationsForUser(long userId) {
        return taskUsers.disableActiveByUserId(userId);
    }

    /** 团队逻辑删除：同事务失效该团队的全部有效成员关系，并在编排末位刷新通知收件。 */
    @Transactional(propagation = Propagation.MANDATORY)
    public int disableTeamRelationsForTeam(int teamId) {
        Set<Long> affected = new LinkedHashSet<>(userTeams.findActiveUserIdsByTeamId(teamId));
        teams.findLeaderIdByTeamId(teamId).ifPresent(affected::add);
        int disabled = userTeams.disableActiveByTeamId(teamId);
        // 修正编排末位经统一端口：顺延/资格重算（B）→ 通知收件关系刷新。
        factCorrection.userFactChanged(affected);
        return disabled;
    }

    /** 部门逻辑删除：其下团队全部不可见，同事务失效成员关系，并在编排末位刷新通知收件。 */
    @Transactional(propagation = Propagation.MANDATORY)
    public int disableTeamRelationsForDepartment(int deptId) {
        Set<Long> affected = new LinkedHashSet<>(userTeams.findActiveUserIdsByDepartmentId(deptId));
        affected.addAll(teams.findLeaderIdsByDeptId(deptId));
        departments.findLeaderIdByDeptId(deptId).ifPresent(affected::add);
        int disabled = userTeams.disableActiveByDepartmentId(deptId);
        // 修正编排末位经统一端口：顺延/资格重算（B）→ 通知收件关系刷新。
        factCorrection.userFactChanged(affected);
        return disabled;
    }

    /**
     * 用户职位或授权事实变化后，按当前权限矩阵重新判定该用户仍能查看哪些关系。
     *
     * <p>只处理仍有效的关系；已失效行不复活。任务关系失去查看资格时清空
     * {@code displayOrder}，团队关系失去可见性时置失效。
     */
    @Transactional(propagation = Propagation.MANDATORY)
    public void reconcileUserViewRelations(long userId) {
        Optional<UserFact> user = actorFacts.findUserFact(userId);
        if (user.isEmpty()) {
            taskUsers.disableActiveByUserId(userId);
            userTeams.disableActiveByUserId(userId);
            return;
        }
        // 快速路径：mng/hie/slf 下本人有效关联必然含“本人”这一关联事实，
        // 无需逐条加载任务；crt/stp 才可能因身份/目标事实失去查看资格。
        PermissionCriterion taskCriterion = criteria.criterion(
                user.get().role(), PermissionOperation.view, PermissionResource.task);
        if (taskCriterion == PermissionCriterion.crt || taskCriterion == PermissionCriterion.stp) {
            reconcileTaskRelations(user.get());
        }
        PermissionCriterion teamCriterion = criteria.criterion(
                user.get().role(), PermissionOperation.view, PermissionResource.team);
        if (teamCriterion != PermissionCriterion.mng) {
            reconcileTeamRelations(user.get());
        }
        // 请求式读取不补建收件关系、不更新资格、不顺延、不创建事件：
        // 通知刷新只由业务写命令经统一修正端口触发（OrganizationFactCorrection）。
    }

    /**
     * 内部运维/外部授权表维护后的全量重算入口。
     *
     * <p>权限矩阵没有公开写接口；若部署方直接维护授权表，可在读取前由写入路径调用
     * 本方法做一次事务性重算。本方法不在只读事务里执行，也不由普通读请求自动触发 ——
     * 全量扫描的代价不应由每次读取承担。
     */
    @Transactional
    public void reconcileAllViewRelations() {
        for (TaskUser relation : taskUsers.findAll()) {
            if (relation.isDisabled()) {
                continue;
            }
            Optional<UserFact> user = actorFacts.findUserFact(relation.getUserId());
            if (user.isEmpty() || !canViewTask(user.get(), relation.getTaskId())) {
                relation.disable();
                taskUsers.save(relation);
            }
        }
        for (UserTeam relation : userTeams.findAll()) {
            if (relation.isDisabled()) {
                continue;
            }
            Optional<UserFact> user = actorFacts.findUserFact(relation.getUserId());
            if (user.isEmpty() || !canViewTeam(user.get(), relation.getTeamId())) {
                relation.disable();
                userTeams.save(relation);
            }
        }
    }

    private void reconcileTaskRelations(UserFact user) {
        for (TaskUser relation : taskUsers.findByUserIdAndDisabledFalseOrderByIdAsc(user.id())) {
            if (!canViewTask(user, relation.getTaskId())) {
                relation.disable();
                taskUsers.save(relation);
            }
        }
    }

    private boolean canViewTask(UserFact user, long taskId) {
        Task task = tasks.findByIdAndDisabledFalse(taskId).orElse(null);
        return task != null && taskPermission.canView(user.id(), task.getId(), task.getCreatorId());
    }

    private void reconcileTeamRelations(UserFact user) {
        for (UserTeam relation : userTeams.findAllByUserIdAndDisabledFalseOrderByIdAsc(user.id())) {
            if (!canViewTeam(user, relation.getTeamId())) {
                relation.disable();
                userTeams.save(relation);
            }
        }
    }

    private boolean canViewTeam(UserFact user, int teamId) {
        Team team = teams.findByTeamIdAndStatus(teamId, RecordStatus.ENABLED).orElse(null);
        if (team == null) {
            return false;
        }
        Department department = departments
                .findByDeptIdAndStatus(team.getDeptId(), RecordStatus.ENABLED)
                .orElse(null);
        if (department == null) {
            return false;
        }
        PermissionCriterion criterion = criteria.criterion(
                user.role(), PermissionOperation.view, PermissionResource.team);
        UserFact leader = team.getLeaderId() == null
                ? null
                : actorFacts.findUserFact(team.getLeaderId()).orElse(null);
        return PermissionEvaluator.allows(
                user, criterion, new ResourceFacts(leader, List.of()), actorFacts::isStrictlyHigher);
    }
}
