package com.pandora.server.services;

import com.pandora.server.repositories.TaskUserRepository;
import com.pandora.server.schema.PermissionCriterion;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.TaskUser;
import com.pandora.server.services.PermissionEvaluator.ResourceFacts;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import org.springframework.stereotype.Component;

import java.util.LinkedHashSet;
import java.util.List;

/**
 * 任务模块的资源权限与审核资格判定。
 *
 * <p>判定走两条<b>互不替代</b>的路径：
 * <ul>
 *   <li><b>查看与增改</b>取权威矩阵「任务」两列的放行准则 —— 准则从
 *       {@code role_permission} 表读取，本类只负责把它落到任务这一种资源上；</li>
 *   <li><b>审核</b>取独立资格 —— 严格高于创建者职位。成为关联人、部门负责人或团队负责人
 *       都不授予它，一般编辑权限也不授予它。</li>
 * </ul>
 *
 * <p>把「审核」和「增改」分成两个方法而不是让审核复用增改，是因为两者的失败语义不同：
 * 一名团队长不能编辑下属创建的任务（员工与团队长用 `crt` 准则），却<em>可以</em>审核它。
 * 合并成一个「有没有权限」的布尔值，这个区别就消失了。
 *
 * <p><b>关联事实</b>：任务的关联人来自 {@code task_user}，只认有效关系
 * （{@code disabled = false}）。`hie` 与 `slf` 把关联人纳入判定，`crt` 仍只比较创建者。
 * 因此「本人关联」在查看与增改上都能成立，而不会把关联人提升成创建者或审核人。
 *
 * <p>本类直接读取关系仓储，而不是依赖 {@link TaskUserService}：后者已经依赖本类，
 * 反向依赖会形成构造环。关系仓储只提供事实，不参与权限判定。
 *
 * <p>见 openspec/specs/backend--role-permission/spec.md 的权威矩阵与
 * openspec/specs/backend--task/spec.md 的审核合同。
 */
@Component
public class TaskPermission {

    private final TaskActorFacts actorFacts;
    private final PermissionCriteria criteria;
    private final TaskUserRepository taskUsers;

    public TaskPermission(TaskActorFacts actorFacts,
                          PermissionCriteria criteria,
                          TaskUserRepository taskUsers) {
        this.actorFacts = actorFacts;
        this.criteria = criteria;
        this.taskUsers = taskUsers;
    }

    /** 任务 看。关联事实只取有效关系；`crt` 仍只认创建者。 */
    public boolean canView(long actorId, long taskId, long creatorId) {
        return allows(actorId, PermissionOperation.view, taskId, creatorId);
    }

    /** 任务 增改。删除是逻辑删除，与新增、修改同属此类。 */
    public boolean canEdit(long actorId, long taskId, long creatorId) {
        return allows(actorId, PermissionOperation.edit, taskId, creatorId);
    }

    /**
     * 创建资格：只比较操作者本人作为创建者，不读取任何关联事实。
     *
     * <p>创建请求里的关联人是任务的<b>内容</b>，不是判定输入。若让创建入口带着请求体
     * 关联人走资源判定，调用方就能通过「把自己列为关联人」改变创建资格；创建时尚无
     * 任务标识，关联事实也还不存在，这种提升在语义上本就不成立。
     */
    public boolean canCreate(long actorId) {
        UserFact actor = fact(actorId);
        return PermissionEvaluator.allows(
                actor, criterion(actorId, PermissionOperation.edit), ResourceFacts.ownedBy(actor));
    }

    /**
     * 审核资格：创建者为操作者当前有效组织范围内的严格下级。
     *
     * <p>刻意<b>不</b>复用 {@link #canEdit}：管理员与创始人同级，因而管理员审不了创始人
     * 创建的任务 —— 若复用完全放行的增改准则，这条资格就被绕过了。
     *
     * <p>关联事实也不参与：成为关联人不授予审核资格，较高职位也不绕过组织范围。
     */
    public boolean canReview(long actorId, long creatorId) {
        return actorFacts.findUserFact(creatorId)
                .map(creator -> PermissionEvaluator.canAudit(fact(actorId), creator,
                        actorFacts::isStrictlyHigher))
                .orElse(false);
    }

    /** Current review scope, using the same atomic qualification as canReview. */
    public List<Long> reviewableCreatorIds(long actorId) {
        return actorFacts.userIdsStrictlyBelow(actorId).stream()
                .filter(id -> canReview(actorId, id)).distinct().toList();
    }

    /**
     * 查看权限的集合查询范围。
     *
     * <p>与 {@link #canView} 同源：{@code creatorIds} 是资源本身关联人（创建者）一侧，
     * {@code associatedUserIds} 是经任务—用户关系成立的关联人一侧。两者在仓储里用
     * {@code OR} 合并，使集合、分页总数与详情对同一任务得出同一结论。
     *
     * <p>{@code unrestricted} 表示不受创建者或关联人限制；{@code allowed} 为
     * {@code false} 表示一条也看不到（`stp`）。`crt` 的关联人集合为空 —— 关联不因
     * 创建者准则放行。
     */
    public TaskViewScope viewScope(long actorId) {
        return switch (criterion(actorId, PermissionOperation.view)) {
            case mng -> TaskViewScope.all();
            case hie -> {
                // 自己或下级：创建者与关联人都按同一组用户判断。
                // 用 LinkedHashSet 去重，避免职位事实异常时集合里出现同一个标识两次。
                LinkedHashSet<Long> related = new LinkedHashSet<>();
                related.add(actorId);
                related.addAll(actorFacts.userIdsStrictlyBelow(actorId));
                List<Long> ids = List.copyOf(related);
                yield TaskViewScope.limited(ids, ids);
            }
            case slf -> TaskViewScope.limited(List.of(actorId), List.of(actorId));
            case crt -> TaskViewScope.limited(List.of(actorId), List.of());
            case stp -> TaskViewScope.none();
        };
    }

    /**
     * 目标人员任务视图的人员级授权。
     *
     * <p>这是<b>人员</b>判断，不能复用 {@link #canView(long, long, long)}：后者需要
     * 具体任务标识与创建者，用一条任务的结果冒充目标人员范围会随任务不同而漂移。
     * 本方法基于当前任务查看准则与职位事实：
     * <ul>
     *   <li>目标必须是有效用户；本人目标始终允许；</li>
     *   <li>准则为完全放行（{@code mng}）时允许他人目标；</li>
     *   <li>准则为 {@code hie} 时只允许职位严格低于查看者的目标；</li>
     *   <li>同级、更高或拦截准则拒绝。</li>
     * </ul>
     *
     * <p>调用方还须继续 AND 查看者原有的任务集合范围；人员级放行不扩大任务可见范围。
     */
    public boolean canViewPersonCalendar(long actorId, long targetUserId) {
        if (actorId == targetUserId) {
            return actorFacts.findUserFact(targetUserId).isPresent();
        }
        if (actorFacts.findUserFact(targetUserId).isEmpty()) {
            return false;
        }
        return switch (criterion(actorId, PermissionOperation.view)) {
            case mng -> true;
            case hie -> actorFacts.isStrictlyHigher(actorId, targetUserId);
            case slf, crt, stp -> false;
        };
    }

    private boolean allows(long actorId,
                           PermissionOperation operation,
                           long taskId,
                           long creatorId) {
        PermissionCriterion criterion = criterion(actorId, operation);
        UserFact direct = actorFacts.findUserFact(creatorId).orElse(null);
        // 只有 hie/slf 需要关联事实；crt/mng/stp 不因关联改变结果，也不必读取关系表。
        ResourceFacts facts = switch (criterion) {
            case hie, slf -> new ResourceFacts(direct, associatedFacts(taskId));
            default -> new ResourceFacts(direct, List.of());
        };
        if (PermissionEvaluator.allows(fact(actorId), criterion, facts)) {
            return true;
        }
        java.util.Set<Long> lower = criterion == PermissionCriterion.hie
                ? java.util.Set.copyOf(actorFacts.userIdsStrictlyBelow(actorId)) : java.util.Set.of();
        return PermissionEvaluator.allows(fact(actorId), criterion, facts,
                (owner, target) -> lower.contains(target));
    }

    /** 任务的有效关联人；失效关系不参与任何判定。 */
    private List<UserFact> associatedFacts(long taskId) {
        return taskUsers.findByTaskIdAndDisabledFalseOrderByIdAsc(taskId).stream()
                .map(TaskUser::getUserId)
                .flatMap(id -> actorFacts.findUserFact(id).stream())
                .toList();
    }

    private PermissionCriterion criterion(long actorId, PermissionOperation operation) {
        return criteria.criterion(actorFacts.roleOf(actorId), operation, PermissionResource.task);
    }

    private UserFact fact(long userId) {
        Role role = actorFacts.roleOf(userId);
        return new UserFact(userId, role);
    }

    /**
     * 集合读取的可见范围。
     *
     * <p>{@code creatorIds} 与 {@code associatedUserIds} 为空时调用方不得发出空集合的
     * {@code IN} 查询：当前矩阵的受限准则至少包含操作者本人，但把这条不变量写进查询
     * 之外，才能让「看不到任何任务」由显式空页表达，而不是依赖数据库对空列表的处理。
     */
    public record TaskViewScope(boolean unrestricted,
                                boolean allowed,
                                List<Long> creatorIds,
                                List<Long> associatedUserIds) {

        public TaskViewScope {
            creatorIds = List.copyOf(creatorIds);
            associatedUserIds = List.copyOf(associatedUserIds);
        }

        static TaskViewScope all() {
            return new TaskViewScope(true, true, List.of(), List.of());
        }

        static TaskViewScope none() {
            return new TaskViewScope(false, false, List.of(), List.of());
        }

        static TaskViewScope limited(List<Long> creatorIds, List<Long> associatedUserIds) {
            return new TaskViewScope(false, true, creatorIds, associatedUserIds);
        }

        /** 操作者本人的关联是否足以看见任务；`hie` 与 `slf` 为真，`crt` 为假。 */
        public boolean associationOf(long userId) {
            return associatedUserIds.contains(userId);
        }
    }
}
