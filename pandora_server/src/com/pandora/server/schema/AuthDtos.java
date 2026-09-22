package com.pandora.server.schema;

import jakarta.validation.constraints.NotBlank;

import java.util.List;

/**
 * 认证相关的数据形状。
 *
 * <p>登录方式本身不在规格内，方案见仓库根 {@code QUESTIONS.md} 的 Q-42。
 */
public final class AuthDtos {

    private AuthDtos() {
    }

    /** 登录请求。凭据是用户名与口令。 */
    public record LoginRequest(
            @NotBlank(message = "用户名不能为空") String username,
            @NotBlank(message = "口令不能为空") String password) {
    }

    /** 登录结果。令牌放 {@code Authorization: Bearer <token>}。 */
    public record LoginResponse(String token, CurrentUser user) {
    }

    /**
     * 当前用户 —— 登录后两端都需要的身份与展示信息。
     *
     * @param id        用户 id
     * @param username  登录名
     * @param name      姓名
     * @param position  职位名（权限判定的依据）
     * @param jobTitle  职称（不参与权限判定，只用于展示）
     * @param age       年龄
     * @param mbti      MBTI
     * @param avatarUrl 头像
     * @param departments 所属部门名称
     * @param teams       所属团队名称
     */
    public record CurrentUser(
            Long id,
            String username,
            String name,
            String position,
            String jobTitle,
            Integer age,
            String mbti,
            String avatarUrl,
            List<String> departments,
            List<String> teams) {
    }
}
