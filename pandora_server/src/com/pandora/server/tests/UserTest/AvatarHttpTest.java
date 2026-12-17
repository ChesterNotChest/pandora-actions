package com.pandora.server.tests.UserTest;


import com.pandora.server.tests.RolePermissionTest.MatrixRolePermissions;
import com.pandora.server.services.UserModule.UserFactsAdapter;
import com.pandora.server.controller.AvatarController;
import com.pandora.server.controller.GlobalExceptionHandler;
import com.pandora.server.services.UserModule.CurrentActorPort;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.User;
import com.pandora.server.services.AvatarService;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.shared.oss.OssStorage;
import com.pandora.server.services.UserModule.AvatarObjectKeys;
import com.pandora.server.services.shared.oss.OssStorage;
import com.pandora.server.services.UserModule.AvatarObjectKeys;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;
import org.springframework.http.MediaType;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;

import java.nio.file.Path;
import java.nio.file.Files;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.multipart;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;

/** 头像 HTTP 合同：本人 multipart 上传、认证取图、ETag/304 与失败状态。 */
public class AvatarHttpTest {

    /** 被 actor port 明确拒绝的无效令牌，用于覆盖“无效令牌 401”分支。 */
    private static final String INVALID_TOKEN = "Bearer invalid-token";

    @TempDir
    Path temp;

    private InMemoryUserRepository users;
    private User employee;
    private MockMvc mvc;
    private AvatarService avatars;
    private TestOssStorage storage;

    @BeforeEach
    void setUp() {
        users = new InMemoryUserRepository();
        employee = users.saveWithPassword(new User("alice", "爱丽丝", Position.STAFF), "password-1");
        storage = new TestOssStorage(temp.resolve("storage-root"));
        CurrentActorPort actors = authorization -> {
            if (authorization == null || authorization.isBlank()
                    || INVALID_TOKEN.equals(authorization)) {
                throw new BusinessException("UNAUTHENTICATED", 401, "登录信息无效或已过期");
            }
            return employee.getId();
        };
        PermissionService permissions = new PermissionService(
                new MatrixRolePermissions(), actors, new UserFactsAdapter(users));
        avatars = new TestAvatarTransactionSimulator(
                users, permissions, new FakeUserLifecycleLock(), storage, "");
        mvc = MockMvcBuilders.standaloneSetup(new AvatarController(permissions, avatars))
                .setControllerAdvice(new GlobalExceptionHandler())
                .build();
    }

    @Test
    @DisplayName("本人上传返回受控 avatarUrl，响应不泄露存储路径")
    void uploadSucceedsWithoutReviewState() throws Exception {
        mvc.perform(multipart("/api/profile/avatar")
                        .file(pngFile())
                        .header("Authorization", "Bearer token"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true))
                .andExpect(jsonPath("$.data.avatarUrl").value(
                        org.hamcrest.Matchers.startsWith(
                                "/api/users/" + employee.getId() + "/avatar?v=")))
                .andExpect(jsonPath("$.data.avatarUrl").value(
                        org.hamcrest.Matchers.not(
                                org.hamcrest.Matchers.containsString("avatars/"))));
    }

    @Test
    @DisplayName("客户端文件名/URL/他人/跨环境 Key 不参与对象选择")
    void clientLocationNeverSelectsObject() throws Exception {
        int puts = storage.putKeys.size();
        int gets = storage.getKeys.size();
        int deletes = storage.deleteKeys.size();
        MockMultipartFile file = new MockMultipartFile(
                "file", "../../intruder.png", "image/png", AvatarTestImages.png(64, 64));
        mvc.perform(multipart("/api/profile/avatar").file(file)
                        .param("path", "../../intruder.png")
                        .param("fileName", "../../intruder.png")
                        .param("url", "https://evil.example/avatar.png")
                        .param("objectKey", "dev/avatars/999/00000000-0000-0000-0000-000000000001.png")
                        .param("otherUser", "999")
                        .param("environment", "other-env")
                        .header("Authorization", "Bearer token"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.avatarUrl").value(
                        org.hamcrest.Matchers.startsWith(
                                "/api/users/" + employee.getId() + "/avatar?v=")))
                .andExpect(jsonPath("$.data.reviewStatus").doesNotExist())
                .andExpect(jsonPath("$.data.pendingReview").doesNotExist());

        String stored = users.findById(employee.getId()).orElseThrow().getAvatarObjectKey();
        assertTrue(stored.startsWith("avatars/" + employee.getId() + "/"));
        assertTrue(AvatarObjectKeys.isOwnedBy(employee.getId(), stored));
        assertFalse(stored.contains("intruder"));
        assertFalse(stored.contains(".."));
        assertEquals(puts + 1, storage.putKeys.size());
        assertEquals(stored, storage.putKeys.get(storage.putKeys.size() - 1));
        assertEquals(gets, storage.getKeys.size(), "客户端位置参数不得触发 GET");
        assertEquals(deletes, storage.deleteKeys.size(), "客户端位置参数不得触发 DELETE");
    }

    @Test
    @DisplayName("认证读取返回 PNG，ETag 可复用为 304")
    void authorizedReadReturnsPngAndPrivateVersionCaching() throws Exception {
        mvc.perform(multipart("/api/profile/avatar")
                        .file(pngFile())
                        .header("Authorization", "Bearer token"))
                .andExpect(status().isOk());

        MvcResult first = mvc.perform(get("/api/users/" + employee.getId() + "/avatar")
                        .header("Authorization", "Bearer token"))
                .andExpect(status().isOk())
                .andExpect(content().contentType(MediaType.IMAGE_PNG))
                .andExpect(header().exists("ETag"))
                .andReturn();
        String etag = first.getResponse().getHeader("ETag");
        assertFalse(etag == null || etag.isBlank());
        assertEquals((byte) 0x89, first.getResponse().getContentAsByteArray()[0]);

        mvc.perform(get("/api/users/" + employee.getId() + "/avatar")
                        .header("Authorization", "Bearer token")
                        .header("If-None-Match", etag))
                .andExpect(status().isNotModified());
    }

    @Test
    void colleagueWithViewPermissionReadsTargetAvatar() throws Exception {
        User colleague = users.saveWithPassword(new User("bob", "同事", Position.STAFF), "password-2");
        avatars.uploadOwn(new UserFact(colleague.getId(), colleague.getPosition().role()), pngFile());

        MvcResult result = mvc.perform(get("/api/users/" + colleague.getId() + "/avatar")
                        .header("Authorization", "Bearer token"))
                .andExpect(status().isOk())
                .andExpect(content().contentType(MediaType.IMAGE_PNG))
                .andExpect(header().exists("ETag"))
                .andReturn();
        assertEquals((byte) 0x89, result.getResponse().getContentAsByteArray()[0]);
    }

    @Test
    @DisplayName("未设置头像读取返回 NOT_FOUND")
    void unsetAvatarReturnsNotFound() throws Exception {
        mvc.perform(get("/api/users/" + employee.getId() + "/avatar")
                        .header("Authorization", "Bearer token"))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.error.code").value("NOT_FOUND"));
    }

    @Test
    @DisplayName("未认证上传与读取均返回 401")
    void unauthenticatedReadNeverCallsOss() throws Exception {
        int gets = storage.getCount;
        mvc.perform(multipart("/api/profile/avatar").file(pngFile()))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.error.code").value("UNAUTHENTICATED"));

        mvc.perform(get("/api/users/" + employee.getId() + "/avatar"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.error.code").value("UNAUTHENTICATED"));
        assertEquals(gets, storage.getCount, "未认证读取不得 GET");
    }

    @Test
    @DisplayName("伪 MIME 上传返回 VALIDATION_FAILED(file)，不改变头像")
    void fakeImageReturnsFieldValidation() throws Exception {
        mvc.perform(multipart("/api/profile/avatar")
                        .file(new MockMultipartFile(
                                "file", "avatar.png", "image/png",
                                "not-an-image".getBytes()))
                        .header("Authorization", "Bearer token"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.file").exists());
    }

    @Test
    @DisplayName("Multipart 超限仍返回结构化 file 校验错误")
    void multipartLimitKeepsStructuredFailure() throws Exception {
        byte[] png = AvatarTestImages.png(64, 64);
        byte[] oversized = new byte[2 * 1024 * 1024 + 1];
        System.arraycopy(png, 0, oversized, 0, png.length);
        mvc.perform(multipart("/api/profile/avatar")
                        .file(new MockMultipartFile("file", "big.png", "image/png", oversized))
                        .header("Authorization", "Bearer token"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.file").exists());
    }

    @Test
    @DisplayName("未设置头像与存储缺失都返回 NOT_FOUND")
    void nullReferenceAndNoSuchKeyReturnNotFound() throws Exception {
        mvc.perform(get("/api/users/" + employee.getId() + "/avatar")
                        .header("Authorization", "Bearer token"))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.error.code").value("NOT_FOUND"));

        employee.setAvatarObjectKey(AvatarObjectKeys.newKey(employee.getId()));
        users.save(employee);
        int before = storage.getCount;
        mvc.perform(get("/api/users/" + employee.getId() + "/avatar")
                        .header("Authorization", "Bearer token"))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.error.code").value("NOT_FOUND"));
        assertEquals(before + 1, storage.getCount, "NoSuchKey 必须真实 GET 一次");
    }

    @Test
    @DisplayName("存储故障返回内部错误而非头像不存在")
    void storageFailureIsInternalErrorNotMissingAvatar() throws Exception {
        mvc.perform(multipart("/api/profile/avatar")
                        .file(pngFile())
                        .header("Authorization", "Bearer token"))
                .andExpect(status().isOk());
        for (OssStorage.OssStorageException.Reason reason : new OssStorage.OssStorageException.Reason[]{
                OssStorage.OssStorageException.Reason.ACCESS_DENIED,
                OssStorage.OssStorageException.Reason.TIMEOUT_UNKNOWN,
                OssStorage.OssStorageException.Reason.CREDENTIALS,
                OssStorage.OssStorageException.Reason.UNAVAILABLE}) {
            int before = storage.getCount;
            storage.getFailureReason = reason;
            mvc.perform(get("/api/users/" + employee.getId() + "/avatar")
                            .header("Authorization", "Bearer token"))
                    .andExpect(status().isInternalServerError())
                    .andExpect(jsonPath("$.error.code").value("INTERNAL_ERROR"));
            assertEquals(before + 1, storage.getCount);
        }
        storage.getFailureReason = null;
    }

    private MockMultipartFile pngFile() {
        return new MockMultipartFile(
                "file", "avatar.png", "image/png",
                AvatarTestImages.png(64, 64));
    }

    @Test
    @DisplayName("缺少头像文件返回字段校验错误而不是服务器内部错误")
    void missingFileReturnsFieldValidation() throws Exception {
        mvc.perform(multipart("/api/profile/avatar")
                        .header("Authorization", "Bearer token"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.file").exists());
    }

    @Test
    @DisplayName("缺失/错名与重复/多余文件部分被拒绝且不写入")
    void duplicateAndMultipleFilePartsRejected() throws Exception {
        // 先建立既有头像引用，作为“不变”基线。
        mvc.perform(multipart("/api/profile/avatar")
                        .file(pngFile())
                        .header("Authorization", "Bearer token"))
                .andExpect(status().isOk());
        String oldKey = users.findById(employee.getId()).orElseThrow().getAvatarObjectKey();
        int puts = storage.putKeys.size();
        int gets = storage.getKeys.size();
        int deletes = storage.deleteKeys.size();

        // 缺失 file：绑定阶段失败，400，沿用既有字段文案。
        mvc.perform(multipart("/api/profile/avatar")
                        .header("Authorization", "Bearer token"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.success").value(false))
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.file").exists());

        // 错误字段名：仅有 other 文件部分，绑定阶段失败。
        mvc.perform(multipart("/api/profile/avatar")
                        .file(new MockMultipartFile("other", "avatar.png", "image/png",
                                AvatarTestImages.png(64, 64)))
                        .header("Authorization", "Bearer token"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.success").value(false))
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.file").exists());

        // 重复同名 file：认证通过后、进入服务前以 400 拒绝。
        mvc.perform(multipart("/api/profile/avatar")
                        .file(pngFile())
                        .file(pngFile())
                        .header("Authorization", "Bearer token"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.success").value(false))
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.file")
                        .value("仅支持上传单个 file 文件部分"))
                .andExpect(content().string(org.hamcrest.Matchers.not(
                        org.hamcrest.Matchers.containsString("avatars/"))));

        // file + 额外文件字段：同样在认证后被拒绝。
        mvc.perform(multipart("/api/profile/avatar")
                        .file(pngFile())
                        .file(new MockMultipartFile("extra", "avatar.png", "image/png",
                                AvatarTestImages.png(64, 64)))
                        .header("Authorization", "Bearer token"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.success").value(false))
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.file").exists());

        // 无效令牌的同类请求：认证解析在形状校验之前，返回 401 且不写入。
        mvc.perform(multipart("/api/profile/avatar")
                        .file(pngFile())
                        .file(pngFile())
                        .header("Authorization", INVALID_TOKEN))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.error.code").value("UNAUTHENTICATED"));

        assertEquals(oldKey, users.findById(employee.getId()).orElseThrow().getAvatarObjectKey());
        assertEquals(puts, storage.putKeys.size(), "拒绝请求不得写 OSS");
        assertEquals(gets, storage.getKeys.size(), "拒绝请求不得 GET");
        assertEquals(deletes, storage.deleteKeys.size(), "拒绝请求不得 DELETE");
    }

    @Test
    @DisplayName("头像 200 与 304 响应带 nosniff 与私有缓存头")
    void avatarResponsesSetNosniff() throws Exception {
        mvc.perform(multipart("/api/profile/avatar")
                        .file(pngFile())
                        .header("Authorization", "Bearer token"))
                .andExpect(status().isOk());

        MvcResult first = mvc.perform(get("/api/users/" + employee.getId() + "/avatar")
                        .header("Authorization", "Bearer token"))
                .andExpect(status().isOk())
                .andExpect(header().string("X-Content-Type-Options", "nosniff"))
                .andExpect(content().contentType(MediaType.IMAGE_PNG))
                .andExpect(header().string("Cache-Control", org.hamcrest.Matchers.allOf(
                        org.hamcrest.Matchers.containsString("private"),
                        org.hamcrest.Matchers.containsString("no-cache"))))
                .andExpect(header().exists("ETag"))
                .andReturn();
        String etag = first.getResponse().getHeader("ETag");
        assertFalse(first.getResponse().getContentAsString().contains("avatars/"));
        assertFalse(first.getResponse().getContentAsString().contains("storage"));

        mvc.perform(get("/api/users/" + employee.getId() + "/avatar")
                        .header("Authorization", "Bearer token")
                        .header("If-None-Match", etag))
                .andExpect(status().isNotModified())
                .andExpect(header().string("X-Content-Type-Options", "nosniff"))
                .andExpect(header().string("Cache-Control", org.hamcrest.Matchers.allOf(
                        org.hamcrest.Matchers.containsString("private"),
                        org.hamcrest.Matchers.containsString("no-cache"))))
                .andExpect(header().string("ETag", etag))
                .andExpect(content().string(""));
    }
}
