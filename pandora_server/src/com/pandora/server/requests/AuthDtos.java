package com.pandora.server.requests;

/**
 * 本人改密的请求形状。
 *
 * <p>本分支不实现认证，所以这里只剩「本人改密」这一个形状 —— 登录请求与
 * 登录结果（令牌、到期时刻、当前身份）属于认证模块，随登录端点一起移出。
 * 保留本形状的是 {@code backend--user}：改密入口在 {@code /api/profile/password}，
 * 请求体由本类描述。
 */
public final class AuthDtos {

    private AuthDtos() {
        // 形状容器，不实例化。
    }

    /**
     * 本人改密。
     *
     * <p>必须带当前口令：规格要求「SHALL NOT 仅凭持有的凭据改密」，这是对
     * 操作者本人的一次重认证。
     *
     * @param currentPassword 当前口令
     * @param newPassword     新口令
     */
    public record ChangePasswordRequest(String currentPassword, String newPassword) {
    }
}
