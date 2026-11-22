package com.pandora.server.services;

import com.pandora.server.ports.OrganizationFactCorrection;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

import java.util.Collection;

/**
 * {@link OrganizationFactCorrection} 的 C 侧实现：统一修正编排入口。
 *
 * <p>调用方（组织人事命令、离职级联、任务写命令）已在本事务内完成事实写入；
 * 本实现按 D8 固定顺序编排：<b>负责人顺延 → 当前唯一审核人解析 → 开放请求收件关系刷新</b>。
 * 前两步由 A/B 的权威接口（负责人顺延、唯一审核人解析）承接，端口尚未落地，
 * 接入位固定在本类编排头部——<b>统一编排因此不能标为完成</b>；第三段按收窄后的
 * C SPEC 只对开放审核/验收请求补建当前合格审核人关系，结果、评论、日志评论与
 * 历史关联事件不重建收件关系，不做全库重算。
 * {@code MANDATORY} 传播拒绝只读事务里的假写，保证普通读取无法触发修正。
 */
@Service
public class OrganizationFactCorrectionService implements OrganizationFactCorrection {

    private final NotificationDeliveryCorrectionService notifications;

    public OrganizationFactCorrectionService(NotificationDeliveryCorrectionService notifications) {
        this.notifications = notifications;
    }

    @Override
    @Transactional(propagation = Propagation.MANDATORY)
    public void userFactChanged(long userId) {
        // 编排：负责人顺延（B 端口待落地，未完成）→ 唯一审核人解析（B 端口待落地，未完成）
        // → 开放请求收件关系刷新（C）。变更用户之外的新合格者：对全部开放请求事件按当前
        // 事实重判（与发布同一候选枚举），覆盖调岗/任命后新获得审核资格的上级。
        notifications.refreshForUser(userId);
        notifications.refreshOpenRequestsForCurrentEligible();
    }

    @Override
    @Transactional(propagation = Propagation.MANDATORY)
    public void userFactChanged(Collection<Long> userIds) {
        notifications.refreshForUsers(userIds);
        notifications.refreshOpenRequestsForCurrentEligible();
    }

    @Override
    @Transactional(propagation = Propagation.MANDATORY)
    public void userDeparted(long userId) {
        // 离职用户由刷新入口按在职事实跳过补齐；其余在职人员中当前仍合格者
        // 对开放请求事件补齐（如原审核人离职后其余严格上级仍可受理）。
        // 顺延后的新唯一审核人定位依赖 B 端口，尚未落地，如实记录未完成。
        notifications.refreshForUser(userId);
        notifications.refreshOpenRequestsForCurrentEligible();
    }

    @Override
    @Transactional(propagation = Propagation.MANDATORY)
    public void taskWritten(long taskId) {
        // 任务写命令只对开放请求补建当前合格审核人关系；结果/评论/历史关联事件不重建。
        notifications.refreshForTask(taskId);
    }
}
