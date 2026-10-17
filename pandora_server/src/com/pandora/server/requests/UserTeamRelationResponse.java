package com.pandora.server.requests;

/**
 * 一条用户—团队成员关系。
 *
 * <p>只含两端的标识：用户姓名、团队名与负责人由用户与团队模块提供，
 * 不在关系模块里复制一份可能过期的副本。用户标识与共享用户事实同为 64 位整数；
 * 团队标识与团队模块同为 32 位整数。
 *
 * <p>见 openspec/specs/backend--user-team/spec.md。
 */
public record UserTeamRelationResponse(
        long userId,
        int teamId
) {
}
