package com.pandora.server.services.NotificationModule;

import com.pandora.server.services.TaskModule.TaskReviewerResolver;

import com.pandora.server.services.TaskModule.TaskResponsibleSuccession;

import com.pandora.server.services.TaskModule.TaskPermission;

import java.util.Collection;

/**
 * 组织与任务事实修正编排的统一端口（design.md D8，C 维护）。
 *
 * <p>事实写入（人员归属命令、部门/团队负责人命令、离职、复职、团队停用/删除、部门归档、
 * 任务创建/实际变更/关联/标签/状态变化）由各业务写命令在持有相应生命周期锁的写事务内完成；
 * 写命令在同一事务末位调用本端口，编排顺序固定为：
 * <b>负责人顺延（B）→ 审核资格重算（B）→ 通知收件关系刷新（C）</b>。
 *
 * <p>负责人顺延调用 B 的 {@code TaskResponsibleSuccession}，唯一审核人解析调用 B 的
 * {@code TaskReviewerResolver}/{@code TaskPermission}；C 不复制、不替代 B 的规则。
 * 本端口只按 D8 定位受影响任务与开放请求，完成 C 的通知关系刷新。
 *
 * <p>普通读取不得调用本端口：请求式读取不补建关系、不更新资格、不顺延、不创建事件。
 */
public interface OrganizationFactCorrection {

    /** 人员组织位置、负责人任命、授权或在职状态（含复职）事实变化后刷新；actor 为真实触发操作者。 */
    void userFactChanged(long userId, long actorId);

    /** 组织停用/删除等批量触达的人员事实变化后逐人刷新；actor 为真实触发操作者。 */
    void userFactChanged(Collection<Long> userIds, long actorId);

    /** 离职级联清理完成后调用；不在职人员由刷新入口内部跳过补齐。 */
    void userDeparted(long userId, long actorId);

    /**
     * 任务创建、实际变更、关联、标签或状态变化写入后刷新该任务的收件关系；
     * 先调用 B 的负责人顺延（幂等，负责人在职时无变化），再只对本任务开放审核/验收请求
     * 补建当前合格审核人关系，结果、评论与历史关联事件不重建。
     */
    void taskWritten(long taskId, long actorId);
}
