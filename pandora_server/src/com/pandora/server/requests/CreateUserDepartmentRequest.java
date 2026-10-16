package com.pandora.server.requests;

/**
 * 新增一条用户—部门归属关系。
 *
 * <p>同一对标识重复提交保持成功幂等语义，不返回冲突。
 *
 * @param userId 用户标识，必填
 * @param deptId 部门标识，必填
 */
public record CreateUserDepartmentRequest(Integer userId, Integer deptId) {
}
