package com.pandora.server.tests.UserTest;

import com.pandora.server.services.UserModule.AvatarPaths;
import com.pandora.server.services.UserModule.AvatarStorage;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;

import java.nio.file.Files;
import java.nio.file.Path;

import static org.junit.jupiter.api.Assertions.assertArrayEquals;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/** 头像存储只接受服务端生成的相对路径，并拒绝越界与跨用户读取。 */
public class AvatarStorageTest {

    @TempDir
    Path temp;

    private AvatarStorage storage;

    @BeforeEach
    void setUp() {
        storage = new AvatarStorage(temp.resolve("storage-root"));
    }

    @Test
    @DisplayName("写入后可读、可删，路径由服务端生成")
    void writesReadsAndDeletes() {
        long userId = 7L;
        String path = AvatarPaths.newStoragePath(userId);
        byte[] bytes = AvatarTestImages.png(32, 32);

        storage.write(userId, path, bytes);

        assertTrue(storage.exists(userId, path));
        assertArrayEquals(bytes, storage.read(userId, path).orElseThrow());
        storage.deleteQuietly(userId, path);
        assertFalse(storage.exists(userId, path));
    }

    @Test
    @DisplayName("路径穿越、绝对路径与跨用户路径都不能读取")
    void rejectsTraversalAndCrossUser() throws Exception {
        Files.write(temp.resolve("secret.png"), new byte[]{1, 2, 3});
        long userId = 7L;
        String otherUserPath = AvatarPaths.newStoragePath(8L);
        storage.write(8L, otherUserPath, AvatarTestImages.png(32, 32));

        assertTrue(storage.read(userId, "../secret.png").isEmpty());
        assertTrue(storage.read(userId, temp.resolve("secret.png").toString()).isEmpty());
        assertTrue(storage.read(userId, otherUserPath).isEmpty());
        assertThrows(IllegalArgumentException.class,
                () -> storage.write(userId, "../escape.png", new byte[]{1}));
    }

    @Test
    @DisplayName("生成 URL 只暴露用户与随机版本，不暴露 root 或存储相对路径")
    void urlDoesNotLeakStorageRoot() {
        long userId = 7L;
        String path = AvatarPaths.newStoragePath(userId);
        String url = AvatarPaths.url(userId, path);

        assertEquals("/api/users/7/avatar?v=" + AvatarPaths.version(path), url);
        assertFalse(url.contains(storage.root().toString()));
        assertFalse(url.contains("avatars/"));
        assertNull(AvatarPaths.url(8L, path));
        assertNull(AvatarPaths.url(userId, "../" + path));
    }

    @Test
    @DisplayName("同路径重复写入失败时不覆盖既有文件")
    void doesNotOverwriteExistingFile() {
        long userId = 7L;
        String path = AvatarPaths.newStoragePath(userId);
        byte[] original = AvatarTestImages.png(32, 32);
        storage.write(userId, path, original);

        assertThrows(IllegalStateException.class,
                () -> storage.write(userId, path, new byte[]{9, 9, 9}));
        assertArrayEquals(original, storage.read(userId, path).orElseThrow());
    }

    @Test
    @DisplayName("root 无法创建时启动失败，不回退工作区或临时目录")
    void rootCannotBeCreatedFailsWithoutFallback() throws Exception {
        Path file = temp.resolve("not-a-directory");
        Files.writeString(file, "not a directory");

        IllegalStateException failure = assertThrows(IllegalStateException.class,
                () -> new AvatarStorage(file));

        assertTrue(failure.getMessage().contains("无法创建头像存储目录"));
        assertTrue(Files.isRegularFile(file));
    }
}
