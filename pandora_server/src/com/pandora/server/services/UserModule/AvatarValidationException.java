package com.pandora.server.services.UserModule;

/** 头像文件内容校验失败；只在服务端内部承载具体原因，对外统一映射到 file 字段。 */
public final class AvatarValidationException extends RuntimeException {

    AvatarValidationException(String message) {
        super(message);
    }
}
