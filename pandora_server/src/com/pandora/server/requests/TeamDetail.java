package com.pandora.server.requests;

import java.time.LocalDateTime;

/**
 * 单团队读取的详细内容。
 *
 * @param teamId     团队标识
 * @param teamName   团队名
 * @param deptId     所属部门标识
 * @param deptName   所属部门名称
 * @param leaderId   负责人标识；尚未任命时为空
 * @param leaderName 负责人姓名；尚未任命或该用户已停用时为空
 * @param status     启用状态，取 {@code ENABLED} / {@code DISABLED}
 * @param createdAt  创建时间
 */
public record TeamDetail(
        Integer teamId,
        String teamName,
        Integer deptId,
        String deptName,
        Integer leaderId,
        String leaderName,
        String status,
        LocalDateTime createdAt
) {
}
