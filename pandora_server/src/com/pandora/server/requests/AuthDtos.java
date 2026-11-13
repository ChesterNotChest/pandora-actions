package com.pandora.server.requests;

import java.time.Instant;

/**
 * 认证与凭据管理的请求与响应形状。
 *
 * <p>令牌是不透明随机串，响应里只有令牌、绝对到期时刻与当前身份，没有
 * 可解读的载荷。口令字段只出现在写入方向的请求里，绝不进入读取形状。
 */
public final class AuthDtos {

    /** 管理端登录/校验通过时由服务端给出的准入结论。 */
    public static final String ADMISSION_GRANTED = "GRANTED";

    /** 员工端会话不适用管理端准入。 */
    public static final String ADMISSION_NOT_APPLICABLE = "NOT_APPLICABLE";

    private AuthDtos() {
        // 形状容器，不实例化。
    }

    /**
     * 登录请求。
     *
     * <p>只有登录名与口令，没有职位、没有「我是管理员」这类客户端声明。
     *
     * @param username 登录名
     * @param password 口令明文，仅在本次请求内使用
     */
    public record LoginRequest(String username, String password) {

        /** 不输出明文口令。 */
        @Override
        public String toString() {
            return "LoginRequest(username=***, password=***)";
        }
    }

    /**
     * 登录成功后的当前身份。
     *
     * @param userId   用户 id
     * @param username 登录名
     * @param realName 姓名
     * @param position 职位名；仅用于展示，不代替服务端授权
     */
    public record AuthUser(Long userId, String username, String realName, String position) {
    }

    /**
     * 登录成功的结果。
     *
     * @param token           访问凭据，后续请求放在 {@code Authorization: Bearer} 里
     * @param expiresAt       访问凭据的绝对到期时刻
     * @param user            当前身份
     * @param adminAdmission  服务端准入结论：GRANTED / NOT_APPLICABLE
     * @param refreshToken    员工端长期刷新凭据；管理端为空。只在登录/刷新响应中交付
     */
    public record LoginResult(
            String token,
            Instant expiresAt,
            AuthUser user,
            String adminAdmission,
            String refreshToken
    ) {

        /** 不输出任何令牌。 */
        @Override
        public String toString() {
            return "LoginResult(expiresAt=" + expiresAt
                    + ", user=" + (user == null ? null : user.userId())
                    + ", adminAdmission=" + adminAdmission
                    + ", refreshable=" + (refreshToken != null)
                    + ", token=<redacted>, refreshToken=<redacted>)";
        }
    }

    /**
     * 已认证会话的校验结果。
     *
     * @param expiresAt      绝对到期时刻
     * @param user           当前身份
     * @param adminAdmission 服务端准入结论
     */
    public record SessionInfo(
            Instant expiresAt,
            AuthUser user,
            String adminAdmission
    ) {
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

        /** 不输出明文口令。 */
        @Override
        public String toString() {
            return "ChangePasswordRequest(currentPassword=***, newPassword=***)";
        }
    }
}
