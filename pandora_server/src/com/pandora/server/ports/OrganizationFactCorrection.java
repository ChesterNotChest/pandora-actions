package com.pandora.server.ports;

import java.util.Collection;

/**
 * 组织与任务事实修正编排的统一端口（design.md D8，C 维护）。
 *
 * <p>事实写入（人员归属命令、部门/团队负责人命令、离职、复职、团队停用/删除、部门归档、
 * 任务创建/实际变更/关联/标签/状态变化）由各业务写命令在持有相应生命周期锁的写事务内完成；
 * 写命令在同一事务末位调用本端口，编排顺序固定为：
 * <b>负责人顺延 → 审核资格重算 → 通知收件关系刷新</b>。
 * 负责人顺延与审核资格重算由 B 提供端口后接入；落地前这两段为显式空段，
 * 本端口当前执行第三段——通知收件关系刷新。
 *
 * <p>普通读取不得调用本端口：请求式读取不补建关系、不更新资格、不顺延、不创建事件。
 */
public interface OrganizationFactCorrection {

    /** 人员组织位置、负责人任命、授权或在职状态（含复职）事实变化后刷新。 */
    void userFactChanged(long userId);

    /** 组织停用/删除等批量触达的人员事实变化后逐人刷新。 */
    void userFactChanged(Collection<Long> userIds);

    /** 离职级联清理完成后调用；不在职人员由刷新入口内部跳过补齐。 */
    void userDeparted(long userId);

    /**
     * 任务创建、实际变更、关联、标签或状态变化写入后，对受影响人员刷新该任务
     * 的既有事件收件关系；可定位受影响任务集合，不做全库重算。
     */
    void taskWritten(long taskId, Collection<Long> affectedUserIds);
}
