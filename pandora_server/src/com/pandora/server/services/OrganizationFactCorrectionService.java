package com.pandora.server.services;

import com.pandora.server.ports.OrganizationFactCorrection;
import com.pandora.server.ports.OrganizationResourceRepairPort;
import com.pandora.server.repositories.TaskRepository;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

import java.util.Collection;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Set;

/**
 * {@link OrganizationFactCorrection} 的 C 侧实现：统一修正编排入口。
 *
 * <p>调用方（组织人事命令、离职级联、任务写命令）已在本事务内完成事实写入；
 * 本实现按 D8 固定顺序编排：<b>负责人顺延（B）→ 当前唯一审核人解析（B）→
 * 开放请求收件关系刷新（C）</b>。负责人顺延直接调用 B 的
 * {@link TaskResponsibleSuccession}；审核资格由 B 的 {@link TaskReviewerResolver}
 * 在通知谓词中只读解析。C 不复制、不替代这两条规则。
 *
 * <p>同一实现也承接 A 的 {@link OrganizationResourceRepairPort}：组织人事命令在
 * 同一事务末位传入受影响人员/部门集合，C 按这些集合定位任务并执行相同顺序。
 *
 * <p>第三段按收窄后的 C SPEC 只对开放审核/验收请求补建当前合格审核人关系，
 * 结果、评论、日志评论与历史关联事件不重建收件关系，不做全库重算。
 * {@code MANDATORY} 传播拒绝只读事务里的假写，保证普通读取无法触发修正。
 */
@Service
public class OrganizationFactCorrectionService implements OrganizationFactCorrection,
        OrganizationResourceRepairPort {

    private final NotificationDeliveryCorrectionService notifications;
    private final TaskResponsibleSuccession succession;
    private final TaskRepository tasks;

    /**
     * A 的组织人事命令未在端口参数中携带操作者；生产环境从共享认证取真实操作者，
     * 直构/无认证测试退回变更集合中的首个用户，保证 B 的版本记录仍可落库。
     */
    @Autowired(required = false)
    private CurrentOperatorProvider currentOperator;

    public OrganizationFactCorrectionService(NotificationDeliveryCorrectionService notifications,
                                             TaskResponsibleSuccession succession,
                                             TaskRepository tasks) {
        this.notifications = notifications;
        this.succession = succession;
        this.tasks = tasks;
    }

    @Override
    @Transactional(propagation = Propagation.MANDATORY)
    public void userFactChanged(long userId, long actorId) {
        userFactChanged(List.of(userId), actorId);
    }

    @Override
    @Transactional(propagation = Propagation.MANDATORY)
    public void userFactChanged(Collection<Long> userIds, long actorId) {
        Set<Long> distinct = distinct(userIds);
        succeedAffectedTasks(distinct, actorId);
        notifications.refreshForUsers(distinct);
        // 变更用户之外的新合格者：对全部开放请求事件按当前事实重判，覆盖调岗/任命后
        // 新获得审核资格的上级；规模受开放请求数约束，不做全库历史重算。
        notifications.refreshOpenRequestsForCurrentEligible();
    }

    @Override
    @Transactional(propagation = Propagation.MANDATORY)
    public void userDeparted(long userId, long actorId) {
        Set<Long> distinct = Set.of(userId);
        succeedAffectedTasks(distinct, actorId);
        // 离职用户由刷新入口按在职事实跳过补齐；其余在职人员中当前仍合格者
        // 对开放请求事件补齐（如原审核人离职后当前唯一审核人切换到上级）。
        notifications.refreshForUser(userId);
        notifications.refreshOpenRequestsForCurrentEligible();
    }

    @Override
    @Transactional(propagation = Propagation.MANDATORY)
    public void taskWritten(long taskId, long actorId) {
        // B 的顺延幂等：负责人在职时无变化；失效时按 B 的规则修正并追加版本。
        succession.succeedIfInvalid(taskId, actorId);
        // 任务写命令只对开放请求补建当前合格审核人关系；结果/评论/历史关联事件不重建。
        notifications.refreshForTask(taskId);
    }

    @Override
    @Transactional(propagation = Propagation.MANDATORY)
    public void repair(Change change) {
        Set<Long> userIds = distinct(change.userIds());
        long actorId = triggerActor(userIds);
        succeedAffectedTasks(userIds, actorId);
        notifications.refreshForUsers(userIds);
        // 部门/团队负责人或成员变化会影响当前唯一审核人；对开放请求统一按当前事实重判。
        // 归档部门任务由普通 getter 排除，修正不会对归档任务写关系或版本。
        notifications.refreshOpenRequestsForCurrentEligible();
    }

    private long triggerActor(Set<Long> userIds) {
        if (currentOperator != null) {
            try {
                PermissionEvaluator.UserFact actor = currentOperator.currentOperator();
                if (actor != null) {
                    return actor.id();
                }
            } catch (RuntimeException ignored) {
                // 无请求上下文的直构/后台路径退回变更集合；不改变业务事实。
            }
        }
        return userIds.stream().findFirst().orElse(0L);
    }

    /** 按当前负责人定位受影响任务，交给 B 的顺延能力；C 不判断顺延规则。 */
    private void succeedAffectedTasks(Set<Long> userIds, long actorId) {
        if (userIds.isEmpty()) {
            return;
        }
        for (Long taskId : tasks.findActiveIdsByResponsibleUserIdIn(userIds)) {
            succession.succeedIfInvalid(taskId, actorId);
        }
    }

    private static Set<Long> distinct(Collection<Long> userIds) {
        Set<Long> distinct = new LinkedHashSet<>();
        if (userIds != null) {
            userIds.stream().filter(id -> id != null && id > 0).forEach(distinct::add);
        }
        return distinct;
    }
}
