package com.pandora.server.adapters;

import com.pandora.server.ports.CurrentActorPort;
import com.pandora.server.services.BusinessException;
import org.springframework.stereotype.Component;

@Component
public class UnavailableCurrentActor implements CurrentActorPort {
    public long authenticatedId(String authorization) {
        throw new BusinessException("UNAUTHENTICATED",401,"身份验证失败，请重新登录");
    }
}
