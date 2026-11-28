package com.pandora.server.tests.UserTest;


import com.pandora.server.tests.RolePermissionTest.MatrixRolePermissions;
import com.pandora.server.services.UserModule.UserFactsAdapter;
import com.pandora.server.controller.AvatarController;
import com.pandora.server.controller.GlobalExceptionHandler;
import com.pandora.server.services.UserModule.CurrentActorPort;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.User;
import com.pandora.server.services.AvatarService;
import com.pandora.server.services.UserModule.AvatarStorage;
import com.pandora.server.services.shared.BusinessException;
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

    @TempDir
    Path temp;

    private InMemoryUserRepository users;
    private User employee;
    private MockMvc mvc;
    private AvatarService avatars;

    @BeforeEach
    void setUp() {
        users = new InMemoryUserRepository();
        employee = users.saveWithPassword(new User("alice", "爱丽丝", Position.STAFF), "password-1");
        AvatarStorage storage = new AvatarStorage(temp.resolve("storage-root"));
        CurrentActorPort actors = authorization -> {
            if (authorization == null || authorization.isBlank()) {
                throw new BusinessException("UNAUTHENTICATED", 401, "登录信息无效或已过期");
            }
            return employee.getId();
        };
        PermissionService permissions = new PermissionService(
                new MatrixRolePermissions(), actors, new UserFactsAdapter(users));
        avatars = new AvatarService(
                users, permissions, new FakeUserLifecycleLock(), storage);
        mvc = MockMvcBuilders.standaloneSetup(new AvatarController(permissions, avatars))
                .setControllerAdvice(new GlobalExceptionHandler())
                .build();
    }

    @Test
    @DisplayName("本人上传返回受控 avatarUrl，响应不泄露存储路径")
    void uploadsOwnAvatarOverHttp() throws Exception {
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
    void multipartPathAndFilenameAreIgnored() throws Exception {
        MockMultipartFile file = new MockMultipartFile("file", "../../intruder.png", "image/png",
                AvatarTestImages.png(64, 64));
        mvc.perform(multipart("/api/profile/avatar").file(file)
                        .param("path", "../../intruder.png")
                        .header("Authorization", "Bearer token"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.avatarUrl").value(
                        org.hamcrest.Matchers.startsWith("/api/users/" + employee.getId() + "/avatar?v=")));

        String stored = users.findById(employee.getId()).orElseThrow().getAvatarPath();
        assertTrue(stored.startsWith("avatars/" + employee.getId() + "/"));
        assertFalse(stored.contains("intruder"));
        assertFalse(stored.contains(".."));
        assertTrue(Files.isRegularFile(temp.resolve("storage-root").resolve(stored)));
        assertFalse(Files.exists(temp.resolve("intruder.png")));
    }

    @Test
    @DisplayName("认证读取返回 PNG，ETag 可复用为 304")
    void readsAvatarWithAuthenticationAndEtag() throws Exception {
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
    void missingAvatarReturnsNotFound() throws Exception {
        mvc.perform(get("/api/users/" + employee.getId() + "/avatar")
                        .header("Authorization", "Bearer token"))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.error.code").value("NOT_FOUND"));
    }

    @Test
    @DisplayName("未认证上传与读取均返回 401")
    void unauthenticatedIsRejected() throws Exception {
        mvc.perform(multipart("/api/profile/avatar").file(pngFile()))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.error.code").value("UNAUTHENTICATED"));

        mvc.perform(get("/api/users/" + employee.getId() + "/avatar"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.error.code").value("UNAUTHENTICATED"));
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
}
