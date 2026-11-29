package com.pandora.server.services.UserModule;

/** 头像替换失败后的独立补偿端口；必须在新事务持用户锁复核当前引用。 */
public interface AvatarCompensationPort {
    void compensateNewObject(long userId, String objectKey);
}
