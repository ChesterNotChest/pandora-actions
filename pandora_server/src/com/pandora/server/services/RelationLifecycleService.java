package com.pandora.server.services;

import com.pandora.server.repositories.DepartmentRepository;
import com.pandora.server.repositories.TaskRepository;
import com.pandora.server.repositories.TaskUserRepository;
import com.pandora.server.repositories.TeamRepository;
import com.pandora.server.schema.Department;
import com.pandora.server.schema.PermissionCriterion;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskUser;
import com.pandora.server.schema.Team;
import com.pandora.server.services.PermissionEvaluator.ResourceFacts;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.Optional;

/** Task association lifecycle only. Organization memberships are single user facts managed by organization commands. */
@Service
public class RelationLifecycleService {

    private final TaskUserRepository taskUsers;


    private final TaskRepository tasks;

    private final TeamRepository teams;

    private final DepartmentRepository departments;

    private final TaskPermission taskPermission;

    private final PermissionCriteria criteria;

    private final TaskActorFacts actorFacts;

    public RelationLifecycleService(TaskUserRepository taskUsers,
                                    TaskRepository tasks,
                                    TeamRepository teams,
                                    DepartmentRepository departments,
                                    TaskPermission taskPermission,
                                    PermissionCriteria criteria,
                                    TaskActorFacts actorFacts) {
        this.taskUsers = taskUsers;
        this.tasks = tasks;
        this.teams = teams;
        this.departments = departments;
        this.taskPermission = taskPermission;
        this.criteria = criteria;
        this.actorFacts = actorFacts;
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
            return;
        }
        // 快速路径：mng/hie/slf 下本人有效关联必然含“本人”这一关联事实，
        // 无需逐条加载任务；crt/stp 才可能因身份/目标事实失去查看资格。
        PermissionCriterion taskCriterion = criteria.criterion(
                user.get().role(), PermissionOperation.view, PermissionResource.task);
        if (taskCriterion == PermissionCriterion.crt || taskCriterion == PermissionCriterion.stp) {
            reconcileTaskRelations(user.get());
        }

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




}
