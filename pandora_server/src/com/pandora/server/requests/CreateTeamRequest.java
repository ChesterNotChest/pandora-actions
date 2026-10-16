package com.pandora.server.requests;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

/**
 * 创建团队。
 *
 * <p>所属部门在创建时指定，此后再无入口改变它 —— 改属请求一律被拒绝。
 *
 * @param teamName 团队名，必填
 * @param deptId   所属部门标识，必填
 * @param leaderId 团队负责人标识；可空，创建时可暂不任命
 */
public record CreateTeamRequest(
        @NotBlank(message = "团队名不能为空")
        @Size(max = 64, message = "团队名不能超过 64 个字符")
        String teamName,
        Integer deptId,
        Integer leaderId
) {
}
