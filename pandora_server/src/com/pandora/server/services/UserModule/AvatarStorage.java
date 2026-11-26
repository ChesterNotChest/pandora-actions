package com.pandora.server.services.UserModule;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import java.io.IOException;
import java.nio.file.AtomicMoveNotSupportedException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import java.nio.file.StandardOpenOption;
import java.util.Optional;
import java.util.UUID;

/**
 * 头像存储：root 可配置、只读写服务端生成的相对路径。
 *
 * <p>所有路径先经 {@link AvatarPaths} 校验用户归属，再解析到 root 内。
 * root 在启动时创建并检查可写；不可用时启动明确失败，不静默退回工作区或临时目录。
 */
@Component
public class AvatarStorage {

    private static final Logger log = LoggerFactory.getLogger(AvatarStorage.class);

    private final Path root;

    @Autowired
    public AvatarStorage(
            @Value("${pandora.avatar.storage-root:./storage}") String storageRoot) {
        this(Path.of(storageRoot));
    }

    /** 测试/显式装配入口。 */
    public AvatarStorage(Path storageRoot) {
        if (storageRoot == null) {
            throw new IllegalArgumentException("头像存储 root 不能为空");
        }
        this.root = storageRoot.toAbsolutePath().normalize();
        try {
            Files.createDirectories(root);
        } catch (IOException ex) {
            throw new IllegalStateException("无法创建头像存储目录: " + root, ex);
        }
        if (!Files.isDirectory(root) || !Files.isWritable(root)) {
            throw new IllegalStateException("头像存储目录不可写: " + root);
        }
    }

    public Path root() {
        return root;
    }

    /**
     * 原子写入一个新头像文件；已存在同路径时失败而不是覆盖。
     */
    public void write(long userId, String storagePath, byte[] bytes) {
        Path target = requireWritableTarget(userId, storagePath);
        Path parent = target.getParent();
        Path temp = parent.resolve(".upload-" + UUID.randomUUID() + ".tmp");
        try {
            Files.createDirectories(parent);
            // rename 在 POSIX/Windows 上可能替换目标；头像名是随机 UUID，
            // 这里仍显式拒绝覆盖，避免任何调用方误用固定路径。
            if (Files.exists(target)) {
                throw new IllegalStateException("头像文件已存在");
            }
            Files.write(temp, bytes, StandardOpenOption.CREATE_NEW, StandardOpenOption.WRITE);
            try {
                Files.move(temp, target, StandardCopyOption.ATOMIC_MOVE);
            } catch (AtomicMoveNotSupportedException unsupported) {
                Files.move(temp, target);
            }
        } catch (IOException ex) {
            // 只清理本次临时文件；目标位置若已有文件，不得因本次失败而删除。
            deleteQuietly(temp);
            throw new IllegalStateException("头像文件写入失败", ex);
        }
    }

    /** 读取已存在的头像；路径非法、越界或文件缺失时为空。 */
    public Optional<byte[]> read(long userId, String storagePath) {
        Optional<Path> path = resolve(userId, storagePath);
        if (path.isEmpty()) {
            return Optional.empty();
        }
        try {
            if (!Files.isRegularFile(path.get()) || Files.size(path.get()) <= 0) {
                return Optional.empty();
            }
            return Optional.of(Files.readAllBytes(path.get()));
        } catch (IOException ex) {
            return Optional.empty();
        }
    }

    public boolean exists(long userId, String storagePath) {
        return resolve(userId, storagePath)
                .filter(Files::isRegularFile)
                .isPresent();
    }

    /** 尽力删除旧文件；失败只记诊断日志，不影响已提交的新头像。 */
    public void deleteQuietly(long userId, String storagePath) {
        resolve(userId, storagePath).ifPresent(this::deleteQuietly);
    }

    private void deleteQuietly(Path path) {
        try {
            Files.deleteIfExists(path);
        } catch (IOException ex) {
            log.warn("旧头像文件删除失败，保留为孤儿文件: {}", path.getFileName(), ex);
        }
    }

    private Path requireWritableTarget(long userId, String storagePath) {
        Path target = AvatarPaths.resolveInside(root, userId, storagePath);
        if (target == null || hasSymlink(target)) {
            throw new IllegalArgumentException("头像存储路径非法");
        }
        return target;
    }

    private Optional<Path> resolve(long userId, String storagePath) {
        if (userId <= 0) {
            return Optional.empty();
        }
        Path path = AvatarPaths.resolveInside(root, userId, storagePath);
        if (path == null || hasSymlink(path)) {
            return Optional.empty();
        }
        return Optional.of(path);
    }

    /**
     * 拒绝 root 内用户目录或文件本身是符号链接，避免被替换到 root 外读取/写入。
     * root 自身允许是挂载卷符号链接。
     */
    private boolean hasSymlink(Path path) {
        Path relative = root.relativize(path);
        Path current = root;
        for (Path part : relative) {
            current = current.resolve(part);
            if (Files.isSymbolicLink(current)) {
                return true;
            }
        }
        return false;
    }
}
