package com.pandora.server.requests;

/**
 * 部门集合读取的摘要：识别与选择一个部门所需的最少字段。
 *
 * @param deptId   部门标识
 * @param deptName 部门名
 * @param leaderId 负责人标识；尚未任命时为空
 */
public record DepartmentSummary(Integer deptId, String deptName, Integer leaderId) {
}
