package com.pandora.server.services.UserModule;

import com.pandora.server.services.UserModule.CurrentActorPort;
import org.springframework.stereotype.Component;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.User;

/**
 * 生产身份解析：从会话凭据得到可信用户，再按会话通道执行管理端准入复核。
 *
 * <p>客户端自报的 {@code X-User-Id}、{@code X-Role} 一律不读。管理端通道在
 * 这里按用户<b>当前</b>职位复核，降级后的第一次管理端请求立即被拒；员工端
 * 通道不受影响。
 */
@Component
public class SessionCurrentActor implements CurrentActorPort {

    private final AuthOperations auth;

    public SessionCurrentActor(AuthOperations auth) {
        this.auth = auth;
    }

    @Override
    public long authenticatedId(String authorization) {
        return auth.currentActorId(authorization);
    }
}
