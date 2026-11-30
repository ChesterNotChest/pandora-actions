package com.pandora.server.tests.UserTest;

import com.pandora.server.services.UserModule.AvatarObjectKeys;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/** 头像对象 Key 的生成、环境/用户归属与公开 URL 形状。 */
public class AvatarObjectKeysTest {

    @Test
    @DisplayName("服务端生成对象 Key，URL 只暴露用户与 UUID 版本")
    void generatesControlledObjectKeyAndVersionedUrl() {
        long userId = 7L;
        String key = AvatarObjectKeys.newKey("dev", userId);

        assertTrue(key.startsWith("dev/avatars/7/"));
        assertTrue(key.endsWith(".png"));
        assertTrue(AvatarObjectKeys.isOwnedBy("dev", userId, key));
        assertNotNull(AvatarObjectKeys.version(key));
        assertTrue(AvatarObjectKeys.url(userId, key)
                .matches("/api/users/7/avatar\\?v=[0-9a-f-]{36}"));
        assertFalse(AvatarObjectKeys.url(userId, key).contains(key));
        assertFalse(AvatarObjectKeys.url(userId, key).contains("avatar_object_key"));
        assertNull(AvatarObjectKeys.url(8L, key));
    }

    @Test
    @DisplayName("拒绝跨用户、跨环境、绝对路径和越界 Key")
    void rejectsForeignOrMalformedAvatarKeys() {
        String key = AvatarObjectKeys.newKey("dev", 7L);
        String uuid = AvatarObjectKeys.version(key);

        assertFalse(AvatarObjectKeys.isOwnedBy(8L, key));
        assertFalse(AvatarObjectKeys.isOwnedBy("prod", 7L, key));
        assertFalse(AvatarObjectKeys.isOwnedBy(
                "dev", 7L, "dev/unexpected/avatars/7/" + uuid + ".png"));
        assertNull(AvatarObjectKeys.url(8L, key));
        assertNull(AvatarObjectKeys.url(7L, "../" + key));
        assertNull(AvatarObjectKeys.url(7L, "/" + key));
        assertNull(AvatarObjectKeys.url(7L, "avatars/8/" + uuid + ".png"));
        assertNull(AvatarObjectKeys.url(7L, "dev/avatars/7/" + uuid + ".gif"));
        assertNull(AvatarObjectKeys.version("dev/avatars/7/" + uuid + ".gif"));
        assertFalse(AvatarObjectKeys.isOwnedBy(7L, key.replace("/avatars/", "/../avatars/")));
        assertThrows(IllegalArgumentException.class,
                () -> AvatarObjectKeys.newKey("../outside", 7L));
        assertThrows(IllegalArgumentException.class,
                () -> AvatarObjectKeys.newKey("", 0L));
    }
}
