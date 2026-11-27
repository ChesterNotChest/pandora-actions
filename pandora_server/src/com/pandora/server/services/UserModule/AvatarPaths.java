package com.pandora.server.services.UserModule;

import java.nio.file.Path;
import java.util.UUID;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * 头像 storage 相对路径的唯一生成与解析入口。
 *
 * <p>数据库只保存形如 {@code avatars/{userId}/{uuid}.png} 的相对路径；
 * 客户端不能提交路径。读取时先按固定形状解析，再校验用户归属与 root 归属，
 * 从而同时挡住绝对路径、反斜杠、{@code ../} 与跨用户路径。
 */
public final class AvatarPaths {

    private static final Pattern SHAPE =
            Pattern.compile("^avatars/(\\d+)/([0-9a-fA-F]{8}-[0-9a-fA-F]{4}-"
                    + "[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12})\\.png$");

    private AvatarPaths() {
    }

    /** 为指定用户生成一个新的存储相对路径。 */
    public static String newStoragePath(long userId) {
        if (userId <= 0) {
            throw new IllegalArgumentException("用户标识无效");
        }
        return "avatars/" + userId + "/" + UUID.randomUUID() + ".png";
    }

    /**
     * 返回受控的头像读取 URL；路径为空、形状非法或用户不匹配时返回 null。
     *
     * <p>URL 只含用户 id 与随机版本参数，不含 storage root、目录层级或文件名。
     */
    public static String url(long userId, String storagePath) {
        Matcher matcher = shapeOf(storagePath);
        if (matcher == null || !matcher.group(1).equals(Long.toString(userId))) {
            return null;
        }
        return "/api/users/" + userId + "/avatar?v=" + matcher.group(2);
    }

    /** 路径是否属于该用户且形状合法；不读取文件。 */
    public static boolean isOwnedBy(long userId, String storagePath) {
        Matcher matcher = shapeOf(storagePath);
        return matcher != null && matcher.group(1).equals(Long.toString(userId));
    }

    /** 路径的随机版本；非法路径返回 null。 */
    public static String version(String storagePath) {
        Matcher matcher = shapeOf(storagePath);
        return matcher == null ? null : matcher.group(2);
    }

    /**
     * 把合法相对路径解析到 root 下；任何越界或形状不符都返回 null。
     */
    static Path resolveInside(Path root, long userId, String storagePath) {
        if (!isOwnedBy(userId, storagePath)) {
            return null;
        }
        Path resolved = root.resolve(storagePath).normalize();
        return resolved.startsWith(root) ? resolved : null;
    }

    private static Matcher shapeOf(String storagePath) {
        if (storagePath == null || storagePath.isEmpty()) {
            return null;
        }
        Matcher matcher = SHAPE.matcher(storagePath);
        return matcher.matches() ? matcher : null;
    }
}
