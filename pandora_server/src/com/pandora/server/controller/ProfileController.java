package com.pandora.server.controller;

import com.pandora.server.requests.ApiResponse;
import com.pandora.server.requests.AuthDtos;
import com.pandora.server.requests.UserDtos;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.RelationReadGate;
import com.pandora.server.services.UserService;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * 本人的资料与口令。
 *
 * <p>路径里没有用户标识 —— <b>目标账号永远是当前登录的人</b>。本人改密能力
 * 因此不可能被用来指定他人：不是靠校验挡住，而是这条路径根本不接受目标账号。
 */
@RestController
@RequestMapping("/api/profile")
public class ProfileController {

    private final PermissionService permissions;
    private final UserService userService;
    private final RelationReadGate relationReadGate;

    public ProfileController(PermissionService permissions,
                             UserService userService,
                             RelationReadGate relationReadGate) {
        this.permissions = permissions;
        this.userService = userService;
        this.relationReadGate = relationReadGate;
    }

    /**
     * 查看本人资料。
     *
     * @param token 认证模块签发的凭据
     */
    @GetMapping
    public ApiResponse<UserDtos.Detail> self(
            @RequestHeader(value = "Authorization", required = false) String token) {
        UserFact actor = permissions.currentActor(token);
        relationReadGate.reconcileBeforeRead(actor.id());
        return ApiResponse.ok(userService.detail(actor, actor.id()));
    }

    /**
     * 修改本人资料。
     *
     * <p>可改字段里没有职位。归属关系也不在这里。
     *
     * @param token   认证模块签发的凭据
     * @param request 变更请求
     */
    @PutMapping
    public ApiResponse<UserDtos.Detail> updateSelf(
            @RequestHeader(value = "Authorization", required = false) String token,
            @RequestBody UserDtos.SelfUpdateRequest request) {
        return ApiResponse.ok(userService.updateSelf(permissions.currentActor(token), request));
    }

    /**
     * 修改本人密码。
     *
     * <p>必须带当前口令 —— 这是对操作者本人的一次重认证，仅凭「已解析出身份」
     * 不足以为改密作证。核验失败按未认证处理，不区分「口令不对」与「没有这个人」。
     *
     * @param token   认证模块签发的凭据
     * @param request 含当前口令与新口令
     */
    @PutMapping("/password")
    public ApiResponse<Void> changePassword(
            @RequestHeader(value = "Authorization", required = false) String token,
            @RequestBody AuthDtos.ChangePasswordRequest request) {
        userService.changeOwnPassword(permissions.currentActor(token),
                request.currentPassword(), request.newPassword());
        return ApiResponse.ok();
    }
}
