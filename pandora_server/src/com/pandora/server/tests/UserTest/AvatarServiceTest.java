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
import com.pandora.server.services.UserModule.AvatarObjectKeys;
import com.pandora.server.services.AvatarService;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.PermissionService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;
import org.springframework.mock.web.MockMultipartFile;

import java.nio.file.Files;
import java.io.ByteArrayInputStream;
import java.awt.image.BufferedImage;
import javax.imageio.ImageIO;
import com.pandora.server.services.UserModule.AvatarImageNormalizer;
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
    private TestOssStorage storage;
    private AvatarService service;
    private User employee;
    private UserFact actor;

    @BeforeEach
    void setUp() {
        users = new InMemoryUserRepository();
        employee = users.saveWithPassword(new User("alice", "爱丽丝", Position.STAFF), "password-1");
        storage = new TestOssStorage(temp.resolve("storage-root"));
        service = new TestAvatarTransactionSimulator(
                users,
                permissionService(new MatrixRolePermissions()),
                new FakeUserLifecycleLock(),
                storage, "");
        actor = new UserFact(employee.getId(), employee.getPosition().role());
    }

    @Test
    @DisplayName("本人上传合法 PNG：落盘、写库并返回不含存储路径的 URL")
    void uploadsToOssWithServerGeneratedKey() {
        UserDtos.AvatarUpload uploaded = service.uploadOwn(actor, pngFile(64, 64));

        User stored = users.findById(employee.getId()).orElseThrow();
        assertNotNull(stored.getAvatarObjectKey());
        assertTrue(stored.getAvatarObjectKey().startsWith(
                "avatars/" + employee.getId() + "/"));
        assertTrue(storage.exists(employee.getId(), stored.getAvatarObjectKey()));
        assertEquals("/api/users/" + employee.getId() + "/avatar?v="
                + AvatarObjectKeys.version(stored.getAvatarObjectKey()), uploaded.avatarUrl());
        assertFalse(uploaded.avatarUrl().contains("storage"));
        assertFalse(uploaded.avatarUrl().contains("avatars/"));
    }

    @Test
    @DisplayName("读取本人头像：返回原字节与带引号的版本 ETag")
    void readsOwnAvatarWithVersionEtag() {
        service.uploadOwn(actor, pngFile(64, 64));
        User stored = users.findById(employee.getId()).orElseThrow();
        byte[] expected = storage.read(employee.getId(), stored.getAvatarObjectKey()).orElseThrow();

        AvatarService.AvatarContent content = service.read(actor, employee.getId());

        assertArrayEquals(expected, content.bytes());
        assertNotNull(content.etag());
        assertTrue(content.etag().startsWith("\""));
        assertTrue(content.etag().endsWith("\""));
        assertEquals(AvatarObjectKeys.version(stored.getAvatarObjectKey()),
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
        String oldPath = users.findById(employee.getId()).orElseThrow().getAvatarObjectKey();

        service.uploadOwn(actor, pngFile(80, 80));

        assertFalse(storage.exists(employee.getId(), oldPath));
        assertTrue(storage.exists(
                employee.getId(),
                users.findById(employee.getId()).orElseThrow().getAvatarObjectKey()));
    }

    @Test
    @DisplayName("数据库保存失败时保留旧值与旧文件，并删除新文件")
    void failedDatabaseWriteKeepsOldAvatarAndCompensatesNewFile() throws Exception {
        service.uploadOwn(actor, pngFile(64, 64));
        User before = users.findById(employee.getId()).orElseThrow();
        String oldPath = before.getAvatarObjectKey();
        byte[] oldBytes = storage.read(employee.getId(), oldPath).orElseThrow();

        FailingUserRepository failing = new FailingUserRepository(users);
        AvatarService failingService = new TestAvatarTransactionSimulator(
                failing,
                permissionService(new MatrixRolePermissions()),
                new FakeUserLifecycleLock(),
                storage, "");
        failing.failNextSave = true;

        assertThrows(IllegalStateException.class,
                () -> failingService.uploadOwn(actor, pngFile(80, 80)));

        assertEquals(oldPath, users.findById(employee.getId()).orElseThrow().getAvatarObjectKey());
        assertArrayEquals(oldBytes, storage.read(employee.getId(), oldPath).orElseThrow());
        assertEquals(1, regularFileCount(employee.getId()));
    }

    @Test
    @DisplayName("新文件写入失败时旧头像与旧文件保持不变")
    void storageWriteFailureKeepsOldAvatar() {
        service.uploadOwn(actor, pngFile(64, 64));
        String oldPath = users.findById(employee.getId()).orElseThrow().getAvatarObjectKey();

        TestOssStorage failingStorage = new TestOssStorage(temp.resolve("other-root")) {
            @Override
            public void put(String key, byte[] content, long length, String contentType) {
                throw new IllegalStateException("模拟对象存储不可写");
            }
        };
        AvatarService failing = new TestAvatarTransactionSimulator(
                users,
                permissionService(new MatrixRolePermissions()),
                new FakeUserLifecycleLock(),
                failingStorage, "");

        assertThrows(IllegalStateException.class,
                () -> failing.uploadOwn(actor, pngFile(80, 80)));

        assertEquals(oldPath, users.findById(employee.getId()).orElseThrow().getAvatarObjectKey());
        assertTrue(storage.exists(employee.getId(), oldPath));
    }

    @Test
    @DisplayName("真实 GIF、损坏内容与伪 MIME 均拒绝且不改变旧值")
    void invalidFormatsNeverReachStorage() throws Exception {
        service.uploadOwn(actor, pngFile(64, 64));
        String oldKey = users.findById(employee.getId()).orElseThrow().getAvatarObjectKey();
        byte[] oldBytes = storage.read(employee.getId(), oldKey).orElseThrow();
        int before = storage.putCount;
        for (byte[] bytes : new byte[][]{gifBytes(), new byte[]{1, 2, 3, 4}}) {
            BusinessException failure = assertThrows(BusinessException.class,
                    () -> service.uploadOwn(actor, new MockMultipartFile(
                            "file", "fake.png", "image/png", bytes)));
            assertEquals("VALIDATION_FAILED", failure.code());
        }
        assertEquals(before, storage.putCount, "非法内容不得调用 PUT");
        assertEquals(oldKey, users.findById(employee.getId()).orElseThrow().getAvatarObjectKey());
        assertArrayEquals(oldBytes, storage.read(employee.getId(), oldKey).orElseThrow());
    }

    @Test
    @DisplayName("宽高两轴与像素边界：非法拒绝且合法/等于边界真实成功")
    void dimensionAndPixelBoundariesRejectBeforeStorage() throws Exception {
        service.uploadOwn(actor, pngFile(64, 64));
        String oldKey = users.findById(employee.getId()).orElseThrow().getAvatarObjectKey();
        byte[] oldBytes = storage.read(employee.getId(), oldKey).orElseThrow();
        int before = storage.putCount;
        for (int[] size : new int[][]{{15, 16}, {16, 15}, {4097, 16},
                {16, 4097}, {4000, 4001}, {4096, 4096}}) {
            BusinessException failure = assertThrows(BusinessException.class,
                    () -> service.uploadOwn(actor, pngFile(size[0], size[1])));
            assertEquals("VALIDATION_FAILED", failure.code());
        }
        assertEquals(before, storage.putCount);
        assertEquals(oldKey, users.findById(employee.getId()).orElseThrow().getAvatarObjectKey());
        assertArrayEquals(oldBytes, storage.read(employee.getId(), oldKey).orElseThrow());

        for (int[] size : new int[][]{{16, 16}, {17, 17}, {4095, 16}, {4096, 16},
                {16, 4095}, {16, 4096}, {3999, 4001}, {4000, 4000}}) {
            service.uploadOwn(actor, pngFile(size[0], size[1]));
            BufferedImage output = ImageIO.read(new ByteArrayInputStream(storage.lastPut));
            assertNotNull(output);
            assertTrue(output.getWidth() <= 512 && output.getHeight() <= 512);
        }
    }

    @Test
    @DisplayName("事务提交后清理旧文件")
    void transactionCommitControlsOldFileCleanup() {
        service.uploadOwn(actor, pngFile(64, 64));
        String oldPath = users.findById(employee.getId()).orElseThrow().getAvatarObjectKey();

        service.uploadOwn(actor, pngFile(80, 80));

        String current = users.findById(employee.getId()).orElseThrow().getAvatarObjectKey();
        assertFalse(storage.exists(employee.getId(), oldPath));
        assertTrue(storage.exists(employee.getId(), current));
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
        stored.setAvatarObjectKey("../secret.png");
        users.save(stored);

        BusinessException failure = assertThrows(BusinessException.class,
                () -> service.read(actor, employee.getId()));
        assertEquals("NOT_FOUND", failure.code());
    }

    @Test
    @DisplayName("跨用户路径不读取他人头像")
    void crossUserPathIsNotFound() {
        long otherUserId = 999L;
        String otherPath = AvatarObjectKeys.newKey(otherUserId);
        storage.write(otherUserId, otherPath, AvatarTestImages.png(32, 32));
        User stored = users.findById(employee.getId()).orElseThrow();
        stored.setAvatarObjectKey(otherPath);
        users.save(stored);

        BusinessException failure = assertThrows(BusinessException.class,
                () -> service.read(actor, employee.getId()));
        assertEquals("NOT_FOUND", failure.code());
    }

    @Test
    @DisplayName("无查看权限读取不访问 OSS")
    void deniedViewNeverReadsOss() {
        service.uploadOwn(actor, pngFile(64, 64));
        int gets = storage.getCount;
        AvatarService denied = new TestAvatarTransactionSimulator(
                users, permissionService(new DenyViewPermissions()),
                new FakeUserLifecycleLock(), storage, "");
        assertEquals("FORBIDDEN", assertThrows(BusinessException.class,
                () -> denied.read(actor, employee.getId())).code());
        assertEquals(gets, storage.getCount);
    }

    @Test
    @DisplayName("头像路径始终由服务端生成，不接受客户端路径")
    void clientCannotChoosePath() {
        service.uploadOwn(actor, pngFile(64, 64));
        String path = users.findById(employee.getId()).orElseThrow().getAvatarObjectKey();

        assertTrue(AvatarObjectKeys.isOwnedBy(employee.getId(), path));
        assertNull(AvatarObjectKeys.url(employee.getId(), "avatars/other/../../x.png"));
        assertNull(AvatarObjectKeys.url(employee.getId(), "/etc/passwd"));
    }

    @Test
    @DisplayName("PNG/JPEG 合法内容归一化后以 PNG 写入 OSS")
    void validContentIsNormalizedBeforePut() throws Exception {
        for (boolean jpeg : new boolean[]{false, true}) {
            byte[] input = jpeg ? jpegBytes(800, 600) : AvatarTestImages.png(800, 600);
            service.uploadOwn(actor, new MockMultipartFile(
                    "file", jpeg ? "avatar.txt" : "avatar.bin",
                    jpeg ? "application/octet-stream" : "text/plain", input));
            assertEquals("image/png", storage.lastPutContentType);
            BufferedImage output = ImageIO.read(new ByteArrayInputStream(storage.lastPut));
            assertNotNull(output);
            assertTrue(output.getWidth() <= 512 && output.getHeight() <= 512);
            assertEquals(4.0 / 3.0,
                    (double) output.getWidth() / output.getHeight(), 0.02);
        }
    }

    @Test
    @DisplayName("2 MiB 前一点、exact 与后一点边界")
    void uploadSizeBoundaryRejectsWithoutOss() throws Exception {
        byte[] png = AvatarTestImages.png(64, 64);
        for (int size : new int[]{AvatarImageNormalizer.MAX_UPLOAD_BYTES - 1,
                AvatarImageNormalizer.MAX_UPLOAD_BYTES}) {
            byte[] bytes = new byte[size];
            System.arraycopy(png, 0, bytes, 0, Math.min(png.length, size));
            service.uploadOwn(actor, new MockMultipartFile("file", "ok.png", "image/png", bytes));
            assertEquals("image/png", storage.lastPutContentType);
        }
        int before = storage.putCount;
        byte[] oversized = new byte[AvatarImageNormalizer.MAX_UPLOAD_BYTES + 1];
        System.arraycopy(png, 0, oversized, 0, png.length);
        BusinessException failure = assertThrows(BusinessException.class,
                () -> service.uploadOwn(actor, new MockMultipartFile(
                        "file", "over.png", "image/png", oversized)));
        assertEquals("VALIDATION_FAILED", failure.code());
        assertEquals(before, storage.putCount);
    }

    @Test
    @DisplayName("非法上传与无权限读取都不访问对象存储")
    void invalidUploadOrPermissionNeverCallsOss() {
        service.uploadOwn(actor, pngFile(64, 64));
        int puts = storage.putCount;
        int gets = storage.getCount;
        assertThrows(BusinessException.class, () -> service.uploadOwn(actor,
                new MockMultipartFile("file", "bad.png", "image/png", "bad".getBytes())));
        assertEquals(puts, storage.putCount);

        AvatarService denied = new TestAvatarTransactionSimulator(
                users, permissionService(new DenyViewPermissions()),
                new FakeUserLifecycleLock(), storage, "");
        BusinessException failure = assertThrows(BusinessException.class,
                () -> denied.read(actor, employee.getId()));
        assertEquals("FORBIDDEN", failure.code());
        assertEquals(gets, storage.getCount, "拒绝读取不得 GET");
    }

    @Test
    void uploadAcceptsWidthBoundariesAndRejectsWidthBelowMinimum() {
        for (int width : new int[]{16, 17, 64, 4095, 4096}) {
            var uploaded = service.uploadOwn(actor, pngFile(width, 16));
            String path = users.findById(employee.getId()).orElseThrow().getAvatarObjectKey();
            assertTrue(storage.exists(employee.getId(), path));
            assertTrue(uploaded.avatarUrl().endsWith(AvatarObjectKeys.version(path)));
        }

        String lastPath = users.findById(employee.getId()).orElseThrow().getAvatarObjectKey();
        var failure = assertThrows(BusinessException.class, () -> service.uploadOwn(actor, pngFile(15, 16)));
        assertEquals("VALIDATION_FAILED", failure.code());
        assertTrue(failure.fields().containsKey("file"));
        assertEquals(lastPath, users.findById(employee.getId()).orElseThrow().getAvatarObjectKey());
        assertTrue(storage.exists(employee.getId(), lastPath));
    }

    private MockMultipartFile pngFile(int width, int height) {
        return new MockMultipartFile(
                "file", "avatar.png", "image/png", AvatarTestImages.png(width, height));
    }

    private static byte[] jpegBytes(int width, int height) throws Exception {
        BufferedImage image = new BufferedImage(width, height, BufferedImage.TYPE_INT_RGB);
        for (int y = 0; y < height; y++) for (int x = 0; x < width; x++)
            image.setRGB(x, y, 0x336699);
        try (var output = new java.io.ByteArrayOutputStream()) {
            assertTrue(ImageIO.write(image, "jpeg", output));
            return output.toByteArray();
        }
    }

    private static byte[] gifBytes() throws Exception {
        BufferedImage image = new BufferedImage(32, 32, BufferedImage.TYPE_INT_RGB);
        try (var output = new java.io.ByteArrayOutputStream()) {
            assertTrue(ImageIO.write(image, "gif", output));
            return output.toByteArray();
        }
    }

    private PermissionService permissionService(RolePermissionRepository repository) {
        CurrentActorPort actors = authorization -> employee.getId();
        return new PermissionService(repository, actors, new UserFactsAdapter(users));
    }

    private long regularFileCount(long userId) throws Exception {
        Path dir = storage.root().resolve("avatars").resolve(Long.toString(userId));
        if (!Files.isDirectory(dir)) return 0;
        try (var files = Files.list(dir)) {
            return files.filter(Files::isRegularFile).count();
        }
    }

    private static final class FailingUserRepository extends InMemoryUserRepository {
        private final InMemoryUserRepository delegate;
        private boolean failNextSave;
        private FailingUserRepository(InMemoryUserRepository delegate) { this.delegate = delegate; }
        @Override public <S extends User> S save(S entity) {
            if (failNextSave) { failNextSave = false; throw new IllegalStateException("simulated"); }
            return delegate.save(entity);
        }
        @Override public Optional<User> findById(Long id) { return delegate.findById(id); }
    }

    private static final class DenyViewPermissions implements RolePermissionRepository {
        private final MatrixRolePermissions delegate = new MatrixRolePermissions();
        @Override public Optional<RolePermission> findActive(Role role, String operation, String resource) {
            if ("view".equals(operation) && "user".equals(resource)) {
                return Optional.of(new RolePermission() {
                    @Override public String getPermissionEntityName() { return "stp:view:user"; }
                });
            }
            return delegate.findActive(role, operation, resource);
        }
        @Override public int insertIfAbsent(String role, String entity, String operation, String resource) {
            throw new UnsupportedOperationException();
        }
    }

}
