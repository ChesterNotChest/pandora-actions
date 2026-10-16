package com.pandora.server.requests;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

/**
 * 修改团队名称与负责人。
 *
 * <p><b>本形状刻意保留 {@code deptId} 字段，尽管它永远不该被使用。</b>
 * 「团队不得改属」要求请求中不得存在任何可改变部门归属的取值；如果这里直接删掉字段，
 * 客户端发来的 {@code deptId} 会被 Jackson 当作未知字段静默丢弃，接口看起来「成功」了，
 * 而调用方以为改属生效了 —— 那是最坏的一种兼容。
 *
 * <p>因此：请求中带有非空 {@code deptId} 时，服务层按改属请求返回 {@code FORBIDDEN}。
 * 字段为空（省略或显式 null）时视为未请求改属。
 *
 * @param teamName 团队名，必填
 * @param leaderId 团队负责人标识；可空
 * @param deptId   所属部门标识；任何非空取值都会被判为改属并拒绝
 */
public record UpdateTeamRequest(
        @NotBlank(message = "团队名不能为空")
        @Size(max = 64, message = "团队名不能超过 64 个字符")
        String teamName,
        Integer leaderId,
        Integer deptId
) {
}
