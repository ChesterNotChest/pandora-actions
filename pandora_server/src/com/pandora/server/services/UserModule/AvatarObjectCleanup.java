package com.pandora.server.services.UserModule;

import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.schema.User;
import com.pandora.server.services.shared.oss.OssStorage;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import java.time.Duration;
import java.time.Instant;

/** 单个头像对象的领域清理判断；事务与异常编排由根 Service 负责。 */
@Component
public class AvatarObjectCleanup {

    private final UserRepository users;
    private final OssStorage storage;
    private final UserLifecycleLockPort lifecycleLock;
    private final String keyPrefix;

    public AvatarObjectCleanup(UserRepository users,
                               ObjectProvider<OssStorage> storageProvider,
                               UserLifecycleLockPort lifecycleLock,
                               @Value("${pandora.oss.key-prefix:}") String keyPrefix) {
        this.users = users;
        this.storage = storageProvider.getIfAvailable();
        this.lifecycleLock = lifecycleLock;
        this.keyPrefix = AvatarObjectKeys.normalizePrefix(keyPrefix);
    }

    /** 独立补偿：只按最新引用判断，不受宽限期影响。 */
    public boolean cleanupIfUnreferenced(long userId, String objectKey) {
        if (!AvatarObjectKeys.isOwnedBy(keyPrefix, userId, objectKey) || storage == null) {
            return false;
        }
        lifecycleLock.lock(userId);
        User user = users.findById(userId).orElse(null);
        if (user == null || objectKey.equals(user.getAvatarObjectKey())) {
            return false;
        }
        storage.delete(objectKey);
        return true;
    }

    /** 周期清理：严格本环境、超过宽限期且不等于当前引用才删除。 */
    public boolean cleanupCandidate(String objectKey, Instant lastModified,
                                    Instant now, Duration grace) {
        Long userId = AvatarObjectKeys.userId(objectKey);
        if (userId == null || !AvatarObjectKeys.isOwnedBy(keyPrefix, userId, objectKey)) {
            return false;
        }
        if (lastModified == null || !lastModified.isBefore(now.minus(grace))) {
            return false;
        }
        return cleanupIfUnreferenced(userId, objectKey);
    }
}
