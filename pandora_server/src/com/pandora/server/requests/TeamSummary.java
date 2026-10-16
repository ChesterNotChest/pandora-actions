package com.pandora.server.requests;

/**
 * 团队集合读取的摘要。
 *
 * <p>含显式的所属部门标识：团队归属不取自负责人的用户—部门关系，故摘要在组织树与
 * 选择器中都必须带上部门，否则调用方只能去猜。
 *
 * @param teamId   团队标识
 * @param teamName 团队名
 * @param deptId   所属部门标识
 * @param leaderId 负责人标识；尚未任命时为空
 */
public record TeamSummary(Integer teamId, String teamName, Integer deptId, Integer leaderId) {
}
