package com.pandora.server.services;

import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.requests.UserDtos;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.schema.User;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.ResourceFacts;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.UserModule.AvatarCompensationPort;
import com.pandora.server.services.UserModule.AvatarImageNormalizer;
import com.pandora.server.services.UserModule.AvatarObjectKeys;
import com.pandora.server.services.UserModule.AvatarValidationException;
import com.pandora.server.services.UserModule.UserLifecycleLockPort;
import com.pandora.server.services.shared.ApiErrors;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.shared.oss.OssStorage;
import com.pandora.server.services.shared.oss.OssStorage.OssStorageException;
import com.pandora.server.services.shared.oss.OssStorage.StoredObject;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import org.springframework.web.multipart.MultipartFile;

import java.io.IOException;
import java.io.InputStream;
import java.util.Arrays;

/**
 * 本人头像写入与受控读取。
 *
 * <p>头像内容先经真实图片校验与归一化，再写入共享 OSS。对象 Key 只由服务端
 * 根据当前用户和随机 UUID 生成，客户端不能提交 Key。读取使用与用户详情同源的
 * {@code user:view} 权限，不把 OSS 地址或 Key 暴露给客户端。
 */
@Service
public class AvatarService {

    private static final Logger log = LoggerFactory.getLogger(AvatarService.class);
    private static final int MAX_READ_BYTES = 8 * 1024 * 1024;

    private final UserRepository users;
    private final PermissionService permissions;
    private final UserLifecycleLockPort lifecycleLock;
    private final OssStorage storage;
    private final String keyPrefix;
    private final AvatarCompensationPort compensation;

    public AvatarService(UserRepository users, PermissionService permissions,
                         UserLifecycleLockPort lifecycleLock, OssStorage storage,
                         @Value("${pandora.oss.key-prefix:}") String keyPrefix) {
        this(users, permissions, lifecycleLock, storage, keyPrefix, null);
    }

    public AvatarService(UserRepository users, PermissionService permissions,
                         UserLifecycleLockPort lifecycleLock, OssStorage storage,
                         String keyPrefix, AvatarCompensationPort compensation) {
        this.users = users;
        this.permissions = permissions;
        this.lifecycleLock = lifecycleLock;
        this.storage = storage;
        this.keyPrefix = AvatarObjectKeys.normalizePrefix(keyPrefix);
        this.compensation = compensation;
    }

    @Autowired
    public AvatarService(UserRepository users, PermissionService permissions,
                         UserLifecycleLockPort lifecycleLock,
                         ObjectProvider<OssStorage> storageProvider,
                         @Value("${pandora.oss.key-prefix:}") String keyPrefix,
                         ObjectProvider<AvatarCompensationPort> compensationProvider) {
        this(users, permissions, lifecycleLock, storageProvider.getIfAvailable(),
                keyPrefix, compensationProvider.getIfAvailable());
    }

    /**
     * 本人上传头像：校验、重编码、写入新对象并在事务内替换引用。
     */
    @Transactional
    public UserDtos.AvatarUpload uploadOwn(UserFact actor, MultipartFile file) {
        if (!TransactionSynchronizationManager.isActualTransactionActive()
                || !TransactionSynchronizationManager.isSynchronizationActive()) {
            throw ApiErrors.internalError("头像替换必须运行在真实事务中");
        }
        byte[] normalized;
        try {
            normalized = AvatarImageNormalizer.normalize(readBytes(file));
        } catch (AvatarValidationException ex) {
            throw BusinessException.invalid("file", ex.getMessage());
        }
        long userId = actor.id();
        lifecycleLock.lock(userId);
        User target = requireExisting(userId);
        permissions.require(actor, PermissionOperation.edit, PermissionResource.user,
                ResourceFacts.ownedBy(actor));

        String oldKey = target.getAvatarObjectKey();
        String newKey = AvatarObjectKeys.newKey(keyPrefix, userId);
        requireStorage();
        boolean[] uploaded = {false};
        TransactionSynchronizationManager.registerSynchronization(
                new TransactionSynchronization() {
                    @Override
                    public void afterCommit() {
                        // 提交成功后才清理旧引用；清理异常绝不影响已提交结果。
                        deleteQuietly(userId, oldKey);
                    }

                    @Override
                    public void afterCompletion(int status) {
                        if (status == STATUS_ROLLED_BACK && uploaded[0]) {
                            compensateQuietly(userId, newKey);
                        }
                        // STATUS_UNKNOWN 保留本次对象；只有明确回滚才补偿删除。
                    }
                });

        storage.put(newKey, normalized, normalized.length, "image/png");
        uploaded[0] = true;

        // 保存异常不在此处猜测事务结果；只恢复当前内存实体，让事务管理器回滚并
        // 触发 afterCompletion。新对象是否补偿删除由实际回滚状态决定。
        target.setAvatarObjectKey(newKey);
        try {
            users.save(target);
        } catch (RuntimeException ex) {
            target.setAvatarObjectKey(oldKey);
            throw ex;
        }
        return new UserDtos.AvatarUpload(AvatarObjectKeys.url(userId, newKey));
    }

    /**
     * 按目标用户读取头像字节；权限与详情同源。
     */
    @Transactional(readOnly = true)
    public AvatarContent read(UserFact actor, Long userId) {
        if (userId == null || userId <= 0) {
            throw BusinessException.invalid("userId", "用户标识不能为空");
        }
        User target = requireExisting(userId);
        permissions.require(actor, PermissionOperation.view, PermissionResource.user,
                ResourceFacts.ownedBy(factOf(target)));

        String objectKey = target.getAvatarObjectKey();
        if (objectKey == null || objectKey.isEmpty()
                || !AvatarObjectKeys.isOwnedBy(keyPrefix, userId, objectKey)) {
            throw ApiErrors.notFound("头像不存在");
        }
        requireStorage();
        try (StoredObject object = storage.get(objectKey)) {
            if (object.length() > MAX_READ_BYTES) {
                throw ApiErrors.internalError("头像对象超出读取上限");
            }
            byte[] bytes;
            try (InputStream content = object.content()) {
                bytes = content.readAllBytes();
            }
            if (bytes.length > MAX_READ_BYTES) {
                throw ApiErrors.internalError("头像对象超出读取上限");
            }
            String version = AvatarObjectKeys.version(objectKey);
            if (version == null) {
                throw ApiErrors.notFound("头像不存在");
            }
            return new AvatarContent(bytes, "\"" + version + "\"");
        } catch (OssStorageException ex) {
            if (ex.reason() == OssStorageException.Reason.NOT_FOUND) {
                throw ApiErrors.notFound("头像不存在");
            }
            throw ApiErrors.internalError("头像存储暂时不可用");
        } catch (IOException ex) {
            throw ApiErrors.internalError("头像存储暂时不可用");
        }
    }

    private void compensateQuietly(long userId, String objectKey) {
        if (compensation == null || storage == null) {
            return;
        }
        try {
            compensation.compensateNewObject(userId, objectKey);
        } catch (RuntimeException ex) {
            // 独立补偿失败绝不覆盖原事务错误；对象留待后续清理扫描。
            log.warn("头像对象独立补偿失败 user={} type={} message={}",
                    userId, ex.getClass().getSimpleName(), ex.getMessage());
        }
    }

    private void deleteQuietly(long userId, String objectKey) {
        if (storage == null) {
            return;
        }
        if (objectKey == null || objectKey.isEmpty()
                || !AvatarObjectKeys.isOwnedBy(keyPrefix, userId, objectKey)) {
            return;
        }
        try {
            storage.delete(objectKey);
        } catch (RuntimeException ex) {
            log.warn("旧头像对象清理异常 user={} type={} message={}",
                    userId, ex.getClass().getSimpleName(), ex.getMessage());
        }
    }

    private void requireStorage() {
        if (storage == null) {
            throw ApiErrors.internalError("头像对象存储未配置");
        }
    }

    private static byte[] readBytes(MultipartFile file) {
        if (file == null || file.isEmpty()) {
            throw BusinessException.invalid("file", "请选择 PNG 或 JPEG 图片");
        }
        if (file.getSize() > AvatarImageNormalizer.MAX_UPLOAD_BYTES) {
            throw BusinessException.invalid("file", "头像不能超过 2 MiB");
        }
        try {
            return file.getBytes();
        } catch (IOException ex) {
            throw BusinessException.invalid("file", "图片内容无法读取");
        }
    }

    private User requireExisting(Long userId) {
        return users.findById(userId)
                .orElseThrow(() -> ApiErrors.notFound("目标用户不存在"));
    }

    private static UserFact factOf(User user) {
        return new UserFact(user.getId(), user.getPosition().role());
    }

    /** 头像字节与受控 ETag。 */
    public record AvatarContent(byte[] bytes, String etag) {
        public AvatarContent {
            bytes = Arrays.copyOf(bytes, bytes.length);
        }

        @Override
        public byte[] bytes() {
            return Arrays.copyOf(bytes, bytes.length);
        }
    }
}
