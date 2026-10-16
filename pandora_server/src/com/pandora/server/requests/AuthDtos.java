package com.pandora.server.requests;

import java.time.LocalDateTime;

/**
 * 认证与凭据管理的请求与响应形状。
 *
 * <p>令牌是不透明的随机串（见 design.md D2），响应里只有令牌本身与到期
 * 时刻，没有可解读的载荷 —— 客户端不需要也不应该从凭据里读出什么。
 */
public final class AuthDtos {

    private AuthDtos() {
        // 形状容器，不实例化。
    }

    /**
     * 登录请求。
     *
     * <p>字段名与错误码刻意保持最少：请求里只有登录名与口令，没有职位、
     * 没有「我是管理员」这类客户端声明 —— 职位一律取自服务端已认证的用户。
     *
     * @param username 登录名
     * @param password 口令明文，仅在本次请求内使用
     */
    public record LoginRequest(String username, String password) {
    }

    /**
     * 登录成功后的当前身份。
     *
     * @param userId   用户 id
     * @param username 登录名
     * @param realName 姓名
     * @param position 职位名
     */
    public record CurrentUser(Long userId, String username, String realName, String position) {
    }

    /**
     * 登录成功的结果。
     *
     * @param token     会话凭据，后续请求放在 {@code Authorization: Bearer} 里
     * @param expiresAt 绝对到期时刻，到点即失效
     * @param user      当前身份，供界面直接渲染，不代替服务端授权
     */
    public record LoginResult(String token, LocalDateTime expiresAt, CurrentUser user) {
    }

    /**
     * 本人改密。
     *
     * <p>必须带当前口令：规格要求「SHALL NOT 仅凭持有的会话凭据改密」，
     * 这是对操作者本人的一次重认证。
     *
     * @param currentPassword 当前口令
     * @param newPassword     新口令
     */
    public record ChangePasswordRequest(String currentPassword, String newPassword) {
    }
}
