package com.pandora.server.ports;

/** 认证模块提供的可信身份；不接收客户端自报的用户或角色。 */
public interface CurrentActorPort {
    long authenticatedId(String authorization);
}
