package com.pandora.server.requests;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

/**
 * 修改部门名称与负责人。
 *
 * <p>请求没有创建者字段：部门老总的修改资格按负责人事实判定，而不是按谁建的部门。
 *
 * @param deptName 部门名，必填
 * @param leaderId 部门负责人标识；可空
 */
public record UpdateDepartmentRequest(
        @NotBlank(message = "部门名不能为空")
        @Size(max = 64, message = "部门名不能超过 64 个字符")
        String deptName,
        Integer leaderId
) {
}
