package com.pandora.server.requests;

/**
 * 一条用户—团队成员关系。
 *
 * <p>只含两端的标识：用户姓名、团队名与负责人属于尚未实现的用户与团队模块，
 * 不在关系模块里复制一份可能过期的副本。
 *
 * <p>见 openspec/specs/backend--user-team/spec.md。
 */
public record UserTeamRelationResponse(
        long userId,
        long teamId
) {
}
