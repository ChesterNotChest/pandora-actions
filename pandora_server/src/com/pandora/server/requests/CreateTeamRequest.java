package com.pandora.server.requests;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

/**
 * 创建团队。
 *
 * <p>所属部门在创建时指定，此后再无入口改变它 —— 改属请求一律被拒绝。
 *
 * <p>负责人可暂缺：未提供或显式传入 null 时创建成功并保持未任命，之后可通过修改
 * 接口指定或更换。暂不任命不降低后续任命校验：指定负责人时仍须存在、职位不超过
 * 团队层级，并已归属团队所属部门。
 *
 * @param teamName 团队名，必填
 * @param deptId   所属部门标识，必填
 * @param leaderId 团队负责人标识；可缺省或为 null，表示创建时暂不任命
 */
public record CreateTeamRequest(
        @NotBlank(message = "团队名不能为空")
        @Size(max = 64, message = "团队名不能超过 64 个字符")
        String teamName,
        Integer deptId,
        Long leaderId
) {
}
