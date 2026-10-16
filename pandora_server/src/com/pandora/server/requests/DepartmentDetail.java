package com.pandora.server.requests;

import java.time.LocalDateTime;

/**
 * 单部门读取的详细内容：在摘要之上补充该场景需要的说明性内容。
 *
 * @param deptId     部门标识
 * @param deptName   部门名
 * @param leaderId   负责人标识；尚未任命时为空
 * @param leaderName 负责人姓名；尚未任命或该用户已停用时为空
 * @param status     启用状态，取 {@code ENABLED} / {@code DISABLED}
 * @param createdAt  创建时间
 */
public record DepartmentDetail(
        Integer deptId,
        String deptName,
        Integer leaderId,
        String leaderName,
        String status,
        LocalDateTime createdAt
) {
}
