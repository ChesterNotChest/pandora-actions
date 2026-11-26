package com.pandora.server.services.UserModule;

import com.pandora.server.services.UserModule.CurrentActorPort;
import com.pandora.server.services.shared.BusinessException;

/**
 * 认证尚未接线时的显式失败实现。
 *
 * <p>生产装配已改用 {@link SessionCurrentActor}；本类不再是 Spring 组件，
 * 只保留给隔离测试与「未接线」场景做显式失败，绝不静默放行。
 */
public class UnavailableCurrentActor implements CurrentActorPort {

    @Override
    public long authenticatedId(String authorization) {
        throw new BusinessException("UNAUTHENTICATED", 401, "身份验证失败，请重新登录");
    }
}
