package com.pandora.server.requests;

import jakarta.validation.constraints.NotNull;

/**
 * 为团队新增一名成员。
 *
 * <p>团队在路径里，用户标识在请求体里：两端都要有，缺任一端无法定位关系。
 * 重复提交同一对标识保持成功幂等（不返回状态冲突）。
 *
 * <p>见 openspec/specs/backend--user-team/spec.md。
 */
public record UserTeamMemberRequest(

        @NotNull(message = "用户标识不能为空")
        Long userId
) {
}
