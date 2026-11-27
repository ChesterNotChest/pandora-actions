package com.pandora.server.services.UserModule;

/**
 * 口令生命周期对会话的最小依赖。
 *
 * <p>改密、管理员重置与离职都需要让旧会话立即失效。用户模块只依赖这个
 * 窄接口，不接触令牌、通道或会话实体；认证模块负责真正的撤销实现。
 */
@FunctionalInterface
public interface SessionRevocation {

    /**
     * 撤销某用户的全部可用会话。
     *
     * @param userId 用户标识
     */
    void revokeAllOf(long userId);
}
