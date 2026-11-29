package com.pandora.server.services.UserModule;

import java.util.UUID;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * 头像对象 Key 的唯一生成、归属校验、版本与读取 URL 入口。
 *
 * <p>Key 形态为 {@code [环境前缀/]avatars/{userId}/{uuid}.png}。客户端不能提交
 * Key；服务端只从本人身份和随机 UUID 生成。读取 URL 继续只暴露用户 id 与
 * UUID 版本参数，不暴露 Bucket、Endpoint、对象 Key 或签名。
 */
public final class AvatarObjectKeys {

    private static final Pattern SHAPE = Pattern.compile(
            "^(?:[A-Za-z0-9][A-Za-z0-9._-]*/)*avatars/(\\d+)/([0-9a-fA-F]{8}-[0-9a-fA-F]{4}-"
                    + "[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12})\\.png$");

    private static final Pattern TAIL = Pattern.compile(
            "^(\\d+)/([0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-"
                    + "[0-9a-fA-F]{4}-[0-9a-fA-F]{12})\\.png$");

    private AvatarObjectKeys() {
    }

    /** 为指定用户生成当前环境默认前缀下的新对象 Key。 */
    public static String newKey(long userId) {
        return newKey("", userId);
    }

    /**
     * 为指定用户生成带环境前缀的新对象 Key；前缀必须是非空的受控路径段。
     */
    public static String newKey(String keyPrefix, long userId) {
        if (userId <= 0) {
            throw new IllegalArgumentException("用户标识无效");
        }
        String prefix = normalizePrefix(keyPrefix);
        String suffix = "avatars/" + userId + "/" + UUID.randomUUID() + ".png";
        return prefix.isEmpty() ? suffix : prefix + "/" + suffix;
    }

    /**
     * 返回受控的头像读取 URL；Key 为空、形状非法或用户不匹配时返回 null。
     */
    public static String url(long userId, String objectKey) {
        Matcher matcher = shapeOf(objectKey);
        if (matcher == null || !matcher.group(1).equals(Long.toString(userId))) {
            return null;
        }
        return "/api/users/" + userId + "/avatar?v=" + matcher.group(2);
    }

    /** Key 是否属于该用户且形状合法；不读取对象存储。 */
    public static boolean isOwnedBy(long userId, String objectKey) {
        Matcher matcher = shapeOf(objectKey);
        return matcher != null && matcher.group(1).equals(Long.toString(userId));
    }

    /** Key 是否属于该环境前缀和该用户；前缀后必须立即是 avatars/{userId}/{uuid}.png。 */
    public static boolean isOwnedBy(String keyPrefix, long userId, String objectKey) {
        String prefix = normalizePrefix(keyPrefix);
        if (objectKey == null || objectKey.isEmpty()) {
            return false;
        }
        String required = prefix.isEmpty() ? "avatars/" : prefix + "/avatars/";
        if (!objectKey.startsWith(required)) {
            return false;
        }
        Matcher matcher = TAIL.matcher(objectKey.substring(required.length()));
        return matcher.matches() && matcher.group(1).equals(Long.toString(userId));
    }

    /** Key 的随机 UUID 版本；非法 Key 返回 null。 */
    public static String version(String objectKey) {
        Matcher matcher = shapeOf(objectKey);
        return matcher == null ? null : matcher.group(2);
    }

    /** Key 中的用户 id；非法 Key 返回 null。 */
    public static Long userId(String objectKey) {
        Matcher matcher = shapeOf(objectKey);
        if (matcher == null) {
            return null;
        }
        try {
            return Long.valueOf(matcher.group(1));
        } catch (NumberFormatException ex) {
            return null;
        }
    }

    /**
     * 规范化环境前缀：去掉首尾斜杠，拒绝绝对路径、反斜杠、空段、`.`/`..`。
     * 返回空串表示当前测试/无前缀环境。
     */
    public static String normalizePrefix(String keyPrefix) {
        String value = keyPrefix == null ? "" : keyPrefix.trim();
        while (value.startsWith("/")) {
            value = value.substring(1);
        }
        while (value.endsWith("/")) {
            value = value.substring(0, value.length() - 1);
        }
        if (value.isEmpty()) {
            return "";
        }
        if (value.contains("\\") || value.contains("://") || value.contains("..")) {
            throw new IllegalArgumentException("环境前缀非法");
        }
        for (String segment : value.split("/", -1)) {
            if (!segment.matches("[A-Za-z0-9][A-Za-z0-9._-]*")) {
                throw new IllegalArgumentException("环境前缀非法");
            }
        }
        return value;
    }

    private static Matcher shapeOf(String objectKey) {
        if (objectKey == null || objectKey.isEmpty()) {
            return null;
        }
        if (objectKey.startsWith("/") || objectKey.contains("\\") || objectKey.contains("..")) {
            return null;
        }
        Matcher matcher = SHAPE.matcher(objectKey);
        return matcher.matches() ? matcher : null;
    }
}
