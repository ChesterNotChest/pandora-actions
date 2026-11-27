package com.pandora.server.services.TaskModule;
import com.pandora.server.services.RolePermissionModule.OrganizationHierarchy;
import com.pandora.server.services.RolePermissionModule.PermissionCriteria;

import com.pandora.server.services.*;

import com.pandora.server.services.TaskModule.TaskOrganizationFacts;

import com.pandora.server.repositories.TaskUserRepository.TaskUserRepository;
import com.pandora.server.schema.PermissionCriterion;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.schema.TaskUser;
import org.springframework.stereotype.Component;

import java.util.ArrayList;
import java.util.List;
import java.util.Objects;
import java.util.Optional;

/**
 * 任务查看、维护与审核资格的唯一判定点。
 *
 * <p>三条互不替代的规则：
 * <ul>
 *   <li><b>看</b>：先读取 {@code role_permission} 的 task:view 准则，再落到 task 专属
 *       约束。{@code hie}/{@code mng} 使用有效组织锚点并集；{@code crt} 只认当前负责人；
 *       {@code slf} 只认当前本人负责或有效关联；{@code stp}/缺格一律拒绝。组织锚点
 *       不因矩阵为 {@code mng} 而绕过任务负责人/关联/部门事实。</li>
 *   <li><b>增改</b>：矩阵为 {@code stp}/缺格时直接拒绝；其余准则仍只认当前
 *       {@code responsible_user_id}，且任务未完成、未归档、负责人仍有效。历史创建人、
 *       审核人、关联人、组织负责人和最高职位都不扩大编辑权。</li>
 *   <li><b>审核</b>：只认 {@link TaskReviewerResolver} 在操作时解析出的唯一当前审核人；
 *       view 准则决定是否可看，edit 的 {@code slf} 不参与审核人身份判定。</li>
 * </ul>
 *
 * <p>全部方法只读：不写任务、负责人、关联、通知、用户或组织数据，也不触发顺延。
 * 集合读取的 {@link TaskViewScope} 与单资源判定使用同一组织事实。
 */
@Component
public class TaskPermission {

    private final TaskOrganizationFacts facts;
    private final OrganizationHierarchy hierarchy;
    private final TaskReviewerResolver reviewers;
    private final TaskUserRepository taskUsers;
    private final PermissionCriteria criteria;

    public TaskPermission(TaskOrganizationFacts facts,
                          OrganizationHierarchy hierarchy,
                          TaskReviewerResolver reviewers,
                          TaskUserRepository taskUsers,
                          PermissionCriteria criteria) {
        this.facts = facts;
        this.hierarchy = hierarchy;
        this.reviewers = reviewers;
        this.taskUsers = taskUsers;
        this.criteria = criteria;
    }

    private PermissionCriterion criterion(long actorId, PermissionOperation operation) {
        TaskOrganizationFacts.Person actor = facts.findPerson(actorId).orElse(null);
        if (actor == null) {
            return PermissionCriterion.stp;
        }
        return criteria.criterion(actor.role(), operation, PermissionResource.task);
    }

    /**
     * 创建资格只要求在职且当前人员节点有效；根用户必须显式选择部门，候选池普通
     * 成员与部门/团队错配、停用成员不能创建。具体部门选择与归属校验由任务服务
     * 在写入事务内完成，并在这里之后用同一条组织事实复核。
     */
    public boolean canCreate(long actorId) {
        TaskOrganizationFacts.Person actor = facts.findPerson(actorId).orElse(null);
        if (actor == null || !actor.active()) {
            return false;
        }
        if (criterion(actorId, PermissionOperation.edit) == PermissionCriterion.stp) {
            return false;
        }
        if (OrganizationHierarchy.isRootRole(actor.role())) {
            return true;
        }
        // 普通成员必须已有有效部门节点：停用/归档部门、部门团队错配或停用团队
        // 都不产生可初始化的任务负责人；候选池无部门人员由服务层给部门校验错误。
        return actor.departmentId() != null
                && hierarchy.hasEffectiveAffiliation(actor);
    }

    /** 查看锚点并集；任务所属部门已删除时普通读取一律 false。 */
    public boolean canView(long actorId, Task task) {
        if (task == null || task.getDepartmentId() == null || task.getResponsibleUserId() == null) {
            // 空归属是脏数据：读取安全拒绝，不在判断中补负责人/部门或写任何数据。
            return false;
        }
        return canView(actorId, task.getId(), task.getDepartmentId(), task.getResponsibleUserId());
    }

    public boolean canView(long actorId, long taskId, Integer departmentId, long responsibleUserId) {
        if (departmentId == null || hierarchy.activeDepartment(departmentId).isEmpty()) {
            return false;
        }
        PermissionCriterion criterion = criterion(actorId, PermissionOperation.view);
        return switch (criterion) {
            case stp -> false;
            case crt -> actorId == responsibleUserId
                    && validPersonAnchor(responsibleUserId, departmentId);
            case slf -> selfAssociationAnchorHit(actorId, taskId, departmentId, responsibleUserId);
            case hie, mng -> hierarchyAnchorHit(actorId, taskId, departmentId, responsibleUserId);
        };
    }

    private boolean hierarchyAnchorHit(long actorId, long taskId, int departmentId,
                                       long responsibleUserId) {
        if (hierarchy.departmentAnchorHit(departmentId, actorId)) {
            return true;
        }
        if (validPersonAnchor(responsibleUserId, departmentId)
                && hierarchy.personAnchorHit(responsibleUserId, actorId)) {
            return true;
        }
        for (long assigneeId : activeAssigneeIds(taskId)) {
            if (validPersonAnchor(assigneeId, departmentId)
                    && hierarchy.personAnchorHit(assigneeId, actorId)) {
                return true;
            }
        }
        return false;
    }

    private boolean selfAssociationAnchorHit(long actorId, long taskId, int departmentId,
                                             long responsibleUserId) {
        if (actorId == responsibleUserId
                && validPersonAnchor(responsibleUserId, departmentId)) {
            return true;
        }
        for (long assigneeId : activeAssigneeIds(taskId)) {
            if (actorId == assigneeId && validPersonAnchor(assigneeId, departmentId)) {
                return true;
            }
        }
        return false;
    }

    /** 当前合法负责人身份本身；不含状态前提，供服务层区分为 403 还是 409。 */
    public boolean isCurrentResponsible(long actorId, Task task) {
        if (task == null || task.getDepartmentId() == null || task.getResponsibleUserId() == null) {
            // 空负责人不能被 unbox 成 0；脏数据只安全拒绝，不读时修复。
            return false;
        }
        return isCurrentResponsible(actorId, task.getDepartmentId(), task.getResponsibleUserId());
    }

    public boolean isCurrentResponsible(long actorId, Integer departmentId,
                                        long responsibleUserId) {
        if (departmentId == null || hierarchy.activeDepartment(departmentId).isEmpty()) {
            return false;
        }
        if (criterion(actorId, PermissionOperation.edit) == PermissionCriterion.stp) {
            return false;
        }
        return actorId == responsibleUserId
                && validPersonAnchor(responsibleUserId, departmentId);
    }

    /** 当前合法负责人才能维护；已完成、待验收与归档均不是可编辑资源。 */
    public boolean canEdit(long actorId, Task task) {
        return task != null
                && task.getStatus() != TaskStatus.CLOSED
                && task.getStatus() != TaskStatus.TO_BE_CLOSED
                && isCurrentResponsible(actorId, task);
    }

    /** 快照形式，供先锁用户再锁任务的关联写入在锁后复核。 */
    public boolean canEdit(long actorId, Integer departmentId, long responsibleUserId,
                           TaskStatus status) {
        if (departmentId == null || status == null
                || status == TaskStatus.CLOSED || status == TaskStatus.TO_BE_CLOSED) {
            return false;
        }
        if (hierarchy.activeDepartment(departmentId).isEmpty()) {
            return false;
        }
        if (criterion(actorId, PermissionOperation.edit) == PermissionCriterion.stp) {
            return false;
        }
        return actorId == responsibleUserId
                && validPersonAnchor(responsibleUserId, departmentId);
    }

    /** 审核只认当前唯一审核人；状态与查看条件由调用方在同一判定中复核。 */
    public boolean canReview(long actorId, Task task) {
        if (task == null || !canView(actorId, task)) {
            return false;
        }
        if (task.getStatus() != TaskStatus.PENDING_REVIEW
                && task.getStatus() != TaskStatus.TO_BE_CLOSED) {
            return false;
        }
        return reviewers.isCurrentReviewer(actorId, task);
    }

    public Optional<Long> currentReviewer(Task task) {
        return reviewers.resolve(task);
    }

    /** 目标人员日历/视图的人员级授权；不授予任务编辑或审核。 */
    public boolean canViewPersonCalendar(long actorId, long targetUserId) {
        if (actorId == targetUserId) {
            return facts.findPerson(targetUserId).filter(TaskOrganizationFacts.Person::active).isPresent();
        }
        TaskOrganizationFacts.Person target = facts.findPerson(targetUserId)
                .filter(TaskOrganizationFacts.Person::active).orElse(null);
        if (target == null) {
            return false;
        }
        return hierarchy.personAnchorHit(targetUserId, actorId);
    }

    /**
     * 目标人员有效关联的只读 SQL 范围。
     *
     * <p>由同一 {@link TaskOrganizationFacts}/{@link OrganizationHierarchy} 事实导出：
     * 在职根用户位于所有部门之上；普通成员必须已有有效部门节点；无部门候选池、
     * 停用部门/团队、部门团队错配都不构成目标关联范围。仓储只消费这里的布尔/部门
     * 参数，不复制另一棵组织树、不读取 rank，也不把目标组织事实落库。
     */
    public TargetAssociationScope targetAssociationScope(long targetUserId) {
        TaskOrganizationFacts.Person target = facts.findPerson(targetUserId).orElse(null);
        if (target == null || !target.active()) {
            return TargetAssociationScope.none();
        }
        if (OrganizationHierarchy.isRootRole(target.role())) {
            return TargetAssociationScope.aboveDepartmentScope();
        }
        if (target.departmentId() == null || !hierarchy.hasEffectiveAffiliation(target)) {
            return TargetAssociationScope.none();
        }
        return TargetAssociationScope.department(target.departmentId());
    }

    /** SQL 目标关联范围；{@code valid=false} 时任何目标任务都不应命中。 */
    public record TargetAssociationScope(boolean valid,
                                         boolean aboveDepartment,
                                         Integer departmentId) {

        public TargetAssociationScope {
            if (!valid) {
                departmentId = null;
            }
        }

        public static TargetAssociationScope none() {
            return new TargetAssociationScope(false, false, null);
        }

        public static TargetAssociationScope aboveDepartmentScope() {
            return new TargetAssociationScope(true, true, null);
        }

        public static TargetAssociationScope department(Integer departmentId) {
            return new TargetAssociationScope(true, false, departmentId);
        }
    }

    /**
     * 集合读取范围。由矩阵 task:view 准则与同一组织事实共同导出：
     * {@code crt} 只取当前负责人，{@code slf} 取本人当前负责/有效关联（根用户跨部门本人范围），
     * {@code hie}/{@code mng} 取组织树范围，{@code stp}/缺格为空。仓储只消费这里的
     * 布尔/部门/团队/本人参数，不复制组织树。
     */
    public TaskViewScope viewScope(long actorId) {
        TaskOrganizationFacts.Person actor = facts.findPerson(actorId).orElse(null);
        if (actor == null || !actor.active()) {
            return TaskViewScope.none();
        }
        PermissionCriterion criterion = criteria.criterion(
                actor.role(), PermissionOperation.view, PermissionResource.task);
        if (criterion == PermissionCriterion.stp) {
            return TaskViewScope.none();
        }
        if (criterion == PermissionCriterion.crt) {
            if (actor.departmentId() == null) {
                return OrganizationHierarchy.isRootRole(actor.role())
                        ? TaskViewScope.owner(actorId, null) : TaskViewScope.none();
            }
            return hierarchy.hasEffectiveAffiliation(actor)
                    ? TaskViewScope.owner(actorId, actor.departmentId())
                    : TaskViewScope.none();
        }
        if (criterion == PermissionCriterion.slf) {
            if (OrganizationHierarchy.isRootRole(actor.role())) {
                return hierarchy.hasEffectiveAffiliation(actor)
                        ? TaskViewScope.selfAny(actorId) : TaskViewScope.none();
            }
            if (actor.departmentId() == null || !hierarchy.hasEffectiveAffiliation(actor)) {
                return TaskViewScope.none();
            }
            return TaskViewScope.self(actorId, actor.departmentId());
        }
        OrganizationHierarchy.CollectionScope scope = hierarchy.collectionScope(actorId);
        return switch (scope.kind()) {
            case ALL -> TaskViewScope.all(actorId);
            case DEPARTMENT -> TaskViewScope.department(actorId, scope.departmentId());
            case TEAM -> TaskViewScope.team(actorId, scope.departmentId(), scope.teamId(),
                    facts.activeMemberIdsOfTeam(scope.teamId()));
            case SELF -> TaskViewScope.self(actorId, scope.departmentId());
            case NONE -> TaskViewScope.none();
        };
    }

    private List<Long> activeAssigneeIds(long taskId) {
        List<Long> ids = new ArrayList<>();
        for (TaskUser relation : taskUsers.findByTaskIdAndDisabledFalseOrderByIdAsc(taskId)) {
            ids.add(relation.getUserId());
        }
        return ids;
    }

    private boolean validPersonAnchor(long personId, int departmentId) {
        TaskOrganizationFacts.Person person = facts.findPerson(personId).orElse(null);
        return hierarchy.belongsToDepartmentOrAbove(person, departmentId);
    }

    /**
     * 集合读取范围。{@code kind=NONE} 表示一条都不可见；其余分支由仓储使用同一
     * 部门/团队/本人谓词，避免取回后再筛导致分页与 total 错位。
     */
    public record TaskViewScope(boolean allowed,
                                Kind kind,
                                long actorId,
                                Integer departmentId,
                                Integer teamId,
                                List<Long> teamMemberIds) {

        public enum Kind {
            ALL, DEPARTMENT, TEAM, SELF, SELF_ANY, OWNER, NONE
        }

        public TaskViewScope {
            teamMemberIds = teamMemberIds == null ? List.of() : List.copyOf(teamMemberIds);
        }

        public static TaskViewScope all(long actorId) {
            return new TaskViewScope(true, Kind.ALL, actorId, null, null, List.of());
        }

        public static TaskViewScope department(long actorId, int departmentId) {
            return new TaskViewScope(true, Kind.DEPARTMENT, actorId, departmentId, null, List.of());
        }

        public static TaskViewScope team(long actorId, int departmentId, int teamId,
                                         List<Long> memberIds) {
            return new TaskViewScope(true, Kind.TEAM, actorId, departmentId, teamId, memberIds);
        }

        public static TaskViewScope self(long actorId, int departmentId) {
            return new TaskViewScope(true, Kind.SELF, actorId, departmentId, null, List.of());
        }

        public static TaskViewScope selfAny(long actorId) {
            return new TaskViewScope(true, Kind.SELF_ANY, actorId, null, null, List.of());
        }

        public static TaskViewScope owner(long actorId, Integer departmentId) {
            return new TaskViewScope(true, Kind.OWNER, actorId, departmentId, null, List.of());
        }

        public static TaskViewScope none() {
            return new TaskViewScope(false, Kind.NONE, 0L, null, null, List.of());
        }

        public boolean unrestricted() {
            return kind == Kind.ALL;
        }

        public boolean associationOf(long userId) {
            return userId == actorId && kind != Kind.NONE;
        }
    }
}
