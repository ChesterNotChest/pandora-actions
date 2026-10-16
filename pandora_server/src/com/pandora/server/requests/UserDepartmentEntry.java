package com.pandora.server.requests;

/**
 * 一条用户—部门归属关系。
 *
 * <p>两个方向（按用户端、按部门端）返回同一种条目，因为它们描述的是同一条关系事实；
 * 查询方向不改变归属本身。
 *
 * @param userId 用户标识
 * @param deptId 部门标识
 */
public record UserDepartmentEntry(Integer userId, Integer deptId) {
}
