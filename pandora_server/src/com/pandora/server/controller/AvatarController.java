package com.pandora.server.controller;

import com.pandora.server.requests.ApiResponse;
import com.pandora.server.requests.UserDtos;
import com.pandora.server.services.AvatarService;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.PermissionService;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.http.CacheControl;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestPart;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;

/**
 * 头像接口。
 *
 * <p>写入路径固定为当前登录用户，没有目标用户参数；读取按用户 id 走与详情
 * 相同的权限判定。返回图片字节的读取接口不套统一 JSON 包装。
 */
@RestController
@RequestMapping("/api")
public class AvatarController {

    private final PermissionService permissions;
    private final AvatarService avatars;

    public AvatarController(PermissionService permissions, AvatarService avatars) {
        this.permissions = permissions;
        this.avatars = avatars;
    }

    /**
     * 本人上传头像；成功立即生效，无审核状态。
     */
    @PostMapping(value = "/profile/avatar", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public ApiResponse<UserDtos.AvatarUpload> uploadOwn(
            @RequestHeader(value = "Authorization", required = false) String token,
            @RequestPart("file") MultipartFile file,
            HttpServletRequest request) {
        UserFact actor = permissions.currentActor(token);
        MultipartFileParts.requireSingleFilePart(request);
        return ApiResponse.ok(avatars.uploadOwn(actor, file));
    }

    /**
     * 读取目标头像；认证与可见权限由 {@link AvatarService} 判定。
     */
    @GetMapping(value = "/users/{userId}/avatar", produces = MediaType.IMAGE_PNG_VALUE)
    public ResponseEntity<byte[]> read(
            @RequestHeader(value = "Authorization", required = false) String token,
            @RequestHeader(value = "If-None-Match", required = false) String ifNoneMatch,
            @PathVariable Long userId) {
        UserFact actor = permissions.currentActor(token);
        AvatarService.AvatarContent content = avatars.read(actor, userId);
        if (content.etag().equals(ifNoneMatch)) {
            return ResponseEntity.status(304)
                    .header("X-Content-Type-Options", "nosniff")
                    .eTag(content.etag())
                    .cacheControl(CacheControl.noCache().cachePrivate())
                    .build();
        }
        return ResponseEntity.ok()
                .header("X-Content-Type-Options", "nosniff")
                .contentType(MediaType.IMAGE_PNG)
                .cacheControl(CacheControl.noCache().cachePrivate())
                .eTag(content.etag())
                .body(content.bytes());
    }
}
