package com.pandora.server.tests.UserTest;


import com.pandora.server.tests.RolePermissionTest.MatrixRolePermissions;
import com.pandora.server.services.UserModule.UserFactsAdapter;
import com.pandora.server.services.UserModule.CurrentActorPort;
import com.pandora.server.repositories.RolePermissionRepository.RolePermissionRepository;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.requests.UserDtos;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.RolePermission;
import com.pandora.server.schema.User;
import com.pandora.server.services.UserModule.AvatarPaths;
import com.pandora.server.services.AvatarService;
import com.pandora.server.services.UserModule.AvatarStorage;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.PermissionService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;
import org.springframework.mock.web.MockMultipartFile;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.assertArrayEquals;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;

/** 头像服务：本人写入、真实格式、替换补偿、读取权限与路径安全。 */
public class AvatarServiceTest {

    @TempDir
    Path temp;

    private InMemoryUserRepository users;
    private AvatarStorage storage;
    private AvatarService service;
    private User employee;
    private UserFact actor;

    @BeforeEach
    void setUp() {
        users = new InMemoryUserRepository();
        employee = users.saveWithPassword(new User("alice", "爱丽丝", Position.STAFF), "password-1");
        storage = new AvatarStorage(temp.resolve("storage-root"));
        service = new AvatarService(
                users,
                permissionService(new MatrixRolePermissions()),
                new FakeUserLifecycleLock(),
                storage);
        actor = new UserFact(employee.getId(), employee.getPosition().role());
    }

    @Test
    @DisplayName("本人上传合法 PNG：落盘、写库并返回不含存储路径的 URL")
    void uploadsOwnAvatar() {
        UserDtos.AvatarUpload uploaded = service.uploadOwn(actor, pngFile(64, 64));

        User stored = users.findById(employee.getId()).orElseThrow();
        assertNotNull(stored.getAvatarPath());
        assertTrue(stored.getAvatarPath().startsWith(
                "avatars/" + employee.getId() + "/"));
        assertTrue(storage.exists(employee.getId(), stored.getAvatarPath()));
        assertEquals("/api/users/" + employee.getId() + "/avatar?v="
                + AvatarPaths.version(stored.getAvatarPath()), uploaded.avatarUrl());
        assertFalse(uploaded.avatarUrl().contains("storage"));
        assertFalse(uploaded.avatarUrl().contains("avatars/"));
    }

    @Test
    @DisplayName("读取本人头像：返回原字节与带引号的版本 ETag")
    void readsOwnAvatarWithVersionEtag() {
        service.uploadOwn(actor, pngFile(64, 64));
        User stored = users.findById(employee.getId()).orElseThrow();
        byte[] expected = storage.read(employee.getId(), stored.getAvatarPath()).orElseThrow();

        AvatarService.AvatarContent content = service.read(actor, employee.getId());

        assertArrayEquals(expected, content.bytes());
        assertNotNull(content.etag());
        assertTrue(content.etag().startsWith("\""));
        assertTrue(content.etag().endsWith("\""));
        assertEquals(AvatarPaths.version(stored.getAvatarPath()),
                content.etag().substring(1, content.etag().length() - 1));
    }

    @Test
    @DisplayName("读取头像的用户标识边界：null 与 0 都按字段校验拒绝")
    void readRejectsNullAndNonPositiveUserIdBoundary() {
        for (Long invalid : new Long[]{null, 0L, -1L}) {
            BusinessException failure = assertThrows(BusinessException.class,
                    () -> service.read(actor, invalid));
            assertEquals("VALIDATION_FAILED", failure.code());
            assertTrue(failure.fields().containsKey("userId"));
        }
    }

    @Test
    @DisplayName("替换成功删除旧文件")
    void replacementDeletesOldFileAfterSuccess() {
        service.uploadOwn(actor, pngFile(64, 64));
        String oldPath = users.findById(employee.getId()).orElseThrow().getAvatarPath();

        service.uploadOwn(actor, pngFile(80, 80));

        assertFalse(storage.exists(employee.getId(), oldPath));
        assertTrue(storage.exists(
                employee.getId(),
                users.findById(employee.getId()).orElseThrow().getAvatarPath()));
    }

    @Test
    @DisplayName("数据库保存失败时保留旧值与旧文件，并删除新文件")
    void failedDatabaseWriteKeepsOldAvatarAndCompensatesNewFile() throws Exception {
        service.uploadOwn(actor, pngFile(64, 64));
        User before = users.findById(employee.getId()).orElseThrow();
        String oldPath = before.getAvatarPath();
        byte[] oldBytes = storage.read(employee.getId(), oldPath).orElseThrow();

        FailingUserRepository failing = new FailingUserRepository(users);
        AvatarService failingService = new AvatarService(
                failing,
                permissionService(new MatrixRolePermissions()),
                new FakeUserLifecycleLock(),
                storage);
        failing.failNextSave = true;

        assertThrows(IllegalStateException.class,
                () -> failingService.uploadOwn(actor, pngFile(80, 80)));

        assertEquals(oldPath, users.findById(employee.getId()).orElseThrow().getAvatarPath());
        assertArrayEquals(oldBytes, storage.read(employee.getId(), oldPath).orElseThrow());
        assertEquals(1, regularFileCount(employee.getId()));
    }

    @Test
    @DisplayName("新文件写入失败时旧头像与旧文件保持不变")
    void storageWriteFailureKeepsOldAvatar() {
        service.uploadOwn(actor, pngFile(64, 64));
        String oldPath = users.findById(employee.getId()).orElseThrow().getAvatarPath();

        AvatarStorage failingStorage = new AvatarStorage(temp.resolve("other-root")) {
            @Override
            public void write(long userId, String storagePath, byte[] bytes) {
                throw new IllegalStateException("模拟磁盘不可写");
            }
        };
        AvatarService failing = new AvatarService(
                users,
                permissionService(new MatrixRolePermissions()),
                new FakeUserLifecycleLock(),
                failingStorage);

        assertThrows(IllegalStateException.class,
                () -> failing.uploadOwn(actor, pngFile(80, 80)));

        assertEquals(oldPath, users.findById(employee.getId()).orElseThrow().getAvatarPath());
        assertTrue(storage.exists(employee.getId(), oldPath));
    }

    @Test
    @DisplayName("伪图片被拒绝且不改变已有头像")
    void invalidImageDoesNotChangeAvatar() throws Exception {
        service.uploadOwn(actor, pngFile(64, 64));
        User before = users.findById(employee.getId()).orElseThrow();
        String oldPath = before.getAvatarPath();

        BusinessException failure = assertThrows(BusinessException.class,
                () -> service.uploadOwn(actor,
                        new MockMultipartFile("file", "fake.png", "image/png",
                                "not-an-image".getBytes())));

        assertEquals("VALIDATION_FAILED", failure.code());
        assertTrue(failure.fields().containsKey("file"));
        assertEquals(oldPath, users.findById(employee.getId()).orElseThrow().getAvatarPath());
        assertTrue(storage.exists(employee.getId(), oldPath));
    }

    @Test
    void tooLargeDimensionReturnsFileValidationAndKeepsOldAvatar() throws Exception {
        service.uploadOwn(actor, pngFile(64, 64));
        String oldPath = users.findById(employee.getId()).orElseThrow().getAvatarPath();
        byte[] oldBytes = storage.read(employee.getId(), oldPath).orElseThrow();

        BusinessException failure = assertThrows(BusinessException.class,
                () -> service.uploadOwn(actor, pngFile(4097, 16)));

        assertEquals("VALIDATION_FAILED", failure.code());
        assertTrue(failure.fields().containsKey("file"));
        assertEquals(oldPath, users.findById(employee.getId()).orElseThrow().getAvatarPath());
        assertArrayEquals(oldBytes, storage.read(employee.getId(), oldPath).orElseThrow());
        assertEquals(1, regularFileCount(employee.getId()));
    }

    @Test
    @DisplayName("事务提交前保留旧文件，afterCommit 才清理旧文件")
    void transactionCommitControlsOldFileCleanup() {
        service.uploadOwn(actor, pngFile(64, 64));
        String oldPath = users.findById(employee.getId()).orElseThrow().getAvatarPath();
        org.springframework.transaction.support.TransactionSynchronizationManager
                .initSynchronization();
        try {
            service.uploadOwn(actor, pngFile(80, 80));

            assertTrue(storage.exists(employee.getId(), oldPath));
            var synchronizations = org.springframework.transaction.support
                    .TransactionSynchronizationManager.getSynchronizations();
            synchronizations.forEach(
                    org.springframework.transaction.support.TransactionSynchronization::afterCommit);
            assertFalse(storage.exists(employee.getId(), oldPath));
        } finally {
            org.springframework.transaction.support.TransactionSynchronizationManager
                    .clearSynchronization();
        }
    }

    @Test
    @DisplayName("未设置头像读取返回 404")
    void missingAvatarIsNotFound() {
        BusinessException failure = assertThrows(BusinessException.class,
                () -> service.read(actor, employee.getId()));
        assertEquals("NOT_FOUND", failure.code());
    }

    @Test
    @DisplayName("越界路径不读出 root 外文件")
    void traversalPathIsNotFound() throws Exception {
        Path secret = storage.root().getParent().resolve("secret.png");
        Files.write(secret, new byte[]{9, 9, 9});
        User stored = users.findById(employee.getId()).orElseThrow();
        stored.setAvatarPath("../secret.png");
        users.save(stored);

        BusinessException failure = assertThrows(BusinessException.class,
                () -> service.read(actor, employee.getId()));
        assertEquals("NOT_FOUND", failure.code());
    }

    @Test
    @DisplayName("跨用户路径不读取他人头像")
    void crossUserPathIsNotFound() {
        long otherUserId = 999L;
        String otherPath = AvatarPaths.newStoragePath(otherUserId);
        storage.write(otherUserId, otherPath, AvatarTestImages.png(32, 32));
        User stored = users.findById(employee.getId()).orElseThrow();
        stored.setAvatarPath(otherPath);
        users.save(stored);

        BusinessException failure = assertThrows(BusinessException.class,
                () -> service.read(actor, employee.getId()));
        assertEquals("NOT_FOUND", failure.code());
    }

    @Test
    @DisplayName("无查看权限读取返回 403")
    void deniedViewCannotRead() {
        service.uploadOwn(actor, pngFile(64, 64));
        AvatarService denied = new AvatarService(
                users,
                permissionService(new DenyViewPermissions()),
                new FakeUserLifecycleLock(),
                storage);

        BusinessException failure = assertThrows(BusinessException.class,
                () -> denied.read(actor, employee.getId()));
        assertEquals("FORBIDDEN", failure.code());
    }

    @Test
    @DisplayName("头像路径始终由服务端生成，不接受客户端路径")
    void clientCannotChoosePath() {
        service.uploadOwn(actor, pngFile(64, 64));
        String path = users.findById(employee.getId()).orElseThrow().getAvatarPath();

        assertTrue(AvatarPaths.isOwnedBy(employee.getId(), path));
        assertNull(AvatarPaths.url(employee.getId(), "avatars/other/../../x.png"));
        assertNull(AvatarPaths.url(employee.getId(), "/etc/passwd"));
    }

    private MockMultipartFile pngFile(int width, int height) {
        return new MockMultipartFile(
                "file", "avatar.png", "image/png", AvatarTestImages.png(width, height));
    }

    private PermissionService permissionService(RolePermissionRepository repository) {
        CurrentActorPort actors = authorization -> employee.getId();
        return new PermissionService(repository, actors, new UserFactsAdapter(users));
    }

    private long regularFileCount(long userId) throws Exception {
        Path dir = storage.root().resolve("avatars").resolve(Long.toString(userId));
        if (!Files.isDirectory(dir)) {
            return 0;
        }
        try (var files = Files.list(dir)) {
            return files.filter(Files::isRegularFile).count();
        }
    }

    private static final class FailingUserRepository extends InMemoryUserRepository {

        private final InMemoryUserRepository delegate;
        private boolean failNextSave;

        private FailingUserRepository(InMemoryUserRepository delegate) {
            this.delegate = delegate;
        }

        @Override
        public <S extends User> S save(S entity) {
            if (failNextSave) {
                failNextSave = false;
                throw new IllegalStateException("模拟数据库写入失败");
            }
            return delegate.save(entity);
        }

        @Override
        public Optional<User> findById(Long id) {
            return delegate.findById(id);
        }
    }

    /** 只把 user:view 改成 stp，其余沿用真实矩阵，用于验证读取仍受权限约束。 */
    private static final class DenyViewPermissions implements RolePermissionRepository {

        private final MatrixRolePermissions delegate = new MatrixRolePermissions();

        @Override
        public Optional<RolePermission> findActive(Role role, String operation, String resource) {
            if ("view".equals(operation) && "user".equals(resource)) {
                return Optional.of(new RolePermission() {
                    @Override
                    public String getPermissionEntityName() {
                        return "stp:view:user";
                    }
                });
            }
            return delegate.findActive(role, operation, resource);
        }

        @Override
        public int insertIfAbsent(String role, String entity, String operation, String resource) {
            throw new UnsupportedOperationException();
        }
    }

    @Test
    void uploadAcceptsWidthBoundariesAndRejectsWidthBelowMinimum() {
        for (int width : new int[]{16, 17, 64, 4095, 4096}) {
            var uploaded = service.uploadOwn(actor, pngFile(width, 16));
            String path = users.findById(employee.getId()).orElseThrow().getAvatarPath();
            assertTrue(storage.exists(employee.getId(), path));
            assertTrue(uploaded.avatarUrl().endsWith(AvatarPaths.version(path)));
        }

        String lastPath = users.findById(employee.getId()).orElseThrow().getAvatarPath();
        var failure = assertThrows(BusinessException.class, () -> service.uploadOwn(actor, pngFile(15, 16)));
        assertEquals("VALIDATION_FAILED", failure.code());
        assertTrue(failure.fields().containsKey("file"));
        assertEquals(lastPath, users.findById(employee.getId()).orElseThrow().getAvatarPath());
        assertTrue(storage.exists(employee.getId(), lastPath));
    }
}
