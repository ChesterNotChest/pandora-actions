package com.pandora.server.services;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.UserModule.AvatarImageNormalizer;
import com.pandora.server.services.UserModule.AvatarPaths;
import com.pandora.server.services.UserModule.AvatarStorage;
import com.pandora.server.services.UserModule.AvatarValidationException;
import com.pandora.server.services.shared.ApiErrors;
import com.pandora.server.services.shared.BusinessException;






import com.pandora.server.services.UserModule.UserLifecycleLockPort;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.requests.UserDtos;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.schema.User;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.ResourceFacts;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import org.springframework.web.multipart.MultipartFile;

import java.io.IOException;
import java.util.Arrays;

/**
 * 本人头像的写入与受控读取。
 *
 * <p>上传只作用于当前登录用户：路径没有目标用户参数，不新增管理员代他人上传的
 * 入口。读取使用与用户详情相同的 {@code user:view} 权限矩阵。
 */
@Service
public class AvatarService {

    private final UserRepository users;
    private final PermissionService permissions;
    private final UserLifecycleLockPort lifecycleLock;
    private final AvatarStorage storage;

    public AvatarService(UserRepository users, PermissionService permissions,
                         UserLifecycleLockPort lifecycleLock, AvatarStorage storage) {
        this.users = users;
        this.permissions = permissions;
        this.lifecycleLock = lifecycleLock;
        this.storage = storage;
    }

    /**
     * 本人上传头像：校验、重编码、落盘并在事务内替换路径。
     */
    @Transactional
    public UserDtos.AvatarUpload uploadOwn(UserFact actor, MultipartFile file) {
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

        String oldPath = target.getAvatarPath();
        String newPath = AvatarPaths.newStoragePath(userId);
        storage.write(userId, newPath, normalized);

        boolean transactionSynchronization = TransactionSynchronizationManager
                .isSynchronizationActive();
        if (transactionSynchronization) {
            TransactionSynchronizationManager.registerSynchronization(
                    new TransactionSynchronization() {
                        @Override
                        public void afterCommit() {
                            storage.deleteQuietly(userId, oldPath);
                        }

                        @Override
                        public void afterCompletion(int status) {
                            if (status != STATUS_COMMITTED) {
                                storage.deleteQuietly(userId, newPath);
                            }
                        }
                    });
        }

        try {
            target.setAvatarPath(newPath);
            users.save(target);
        } catch (RuntimeException ex) {
            target.setAvatarPath(oldPath);
            storage.deleteQuietly(userId, newPath);
            throw ex;
        }

        if (!transactionSynchronization) {
            // 仅测试替身/无事务上下文会走到这里；生产路径由 afterCommit 清理旧文件。
            storage.deleteQuietly(userId, oldPath);
        }
        return new UserDtos.AvatarUpload(AvatarPaths.url(userId, newPath));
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

        String path = target.getAvatarPath();
        if (path == null || path.isEmpty()) {
            throw ApiErrors.notFound("头像不存在");
        }
        byte[] bytes = storage.read(userId, path)
                .orElseThrow(() -> ApiErrors.notFound("头像不存在"));
        String version = AvatarPaths.version(path);
        return new AvatarContent(bytes, "\"" + version + "\"");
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
