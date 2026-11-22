package com.pandora.server.services;

import com.pandora.server.ports.OrganizationFactCorrection;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

import java.util.Collection;

/**
 * {@link OrganizationFactCorrection} 的 C 侧实现：统一修正编排入口。
 *
 * <p>调用方（A/B 写命令、组织停用、离职级联、任务写命令）已在本事务内完成事实写入；
 * 本实现按 D8 固定顺序编排。B 的「负责人顺延」「审核资格重算」端口落地前为显式空段，
 * 接入点即本类，不在通知模块外散落第二套刷新调用。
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
        // 负责人顺延（B 端口待接入）→ 审核资格重算（B 端口待接入）→ 收件关系刷新。
        notifications.refreshForUser(userId);
    }

    @Override
    @Transactional(propagation = Propagation.MANDATORY)
    public void userFactChanged(Collection<Long> userIds) {
        notifications.refreshForUsers(userIds);
    }

    @Override
    @Transactional(propagation = Propagation.MANDATORY)
    public void userDeparted(long userId) {
        // 离职用户由刷新入口按在职事实跳过补齐，保持编排完整性（幂等）。
        notifications.refreshForUser(userId);
    }

    @Override
    @Transactional(propagation = Propagation.MANDATORY)
    public void taskWritten(long taskId, Collection<Long> affectedUserIds) {
        notifications.refreshForTask(taskId, affectedUserIds);
    }
}
