package com.pandora.server.requests;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

/**
 * 创建部门。
 *
 * <p>请求不带创建者字段 —— 创建者身份来自当前操作者，创建资格由服务层判定
 * （只放行管理员与创始人）。
 *
 * @param deptName 部门名，必填
 * @param leaderId 部门负责人标识；可空，创建时可暂不任命
 */
public record CreateDepartmentRequest(
        @NotBlank(message = "部门名不能为空")
        @Size(max = 64, message = "部门名不能超过 64 个字符")
        String deptName,
        Integer leaderId
) {
}
