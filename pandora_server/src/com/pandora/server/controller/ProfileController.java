package com.pandora.server.controller;

import com.pandora.server.requests.ApiResponse;
import com.pandora.server.requests.AuthDtos;
import com.pandora.server.requests.UserDtos;
import com.pandora.server.schema.User;
import com.pandora.server.services.UserService;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestAttribute;
import org.springframework.web.bind.annotation.RequestBody;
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

    private final UserService userService;

    public ProfileController(UserService userService) {
        this.userService = userService;
    }

    /**
     * 查看本人资料。
     *
     * @param actor 当前身份
     */
    @GetMapping
    public ApiResponse<UserDtos.Detail> self(
            @RequestAttribute(AuthInterceptor.AUTHENTICATED_USER) User actor) {
        return ApiResponse.ok(userService.detail(actor, actor.getId()));
    }

    /**
     * 修改本人资料。
     *
     * <p>可改字段里没有职位。归属关系也不在这里。
     *
     * @param actor   当前身份
     * @param request 变更请求
     */
    @PutMapping
    public ApiResponse<UserDtos.Detail> updateSelf(
            @RequestAttribute(AuthInterceptor.AUTHENTICATED_USER) User actor,
            @RequestBody UserDtos.SelfUpdateRequest request) {
        return ApiResponse.ok(userService.updateSelf(actor, request));
    }

    /**
     * 修改本人密码。
     *
     * <p>必须带当前口令 —— 这是对操作者本人的一次重认证，仅凭「已解析出身份」
     * 不足以为改密作证。核验失败按未认证处理，不区分「口令不对」与「没有这个人」。
     *
     * @param actor   当前身份
     * @param request 含当前口令与新口令
     */
    @PutMapping("/password")
    public ApiResponse<Void> changePassword(
            @RequestAttribute(AuthInterceptor.AUTHENTICATED_USER) User actor,
            @RequestBody AuthDtos.ChangePasswordRequest request) {
        userService.changeOwnPassword(actor, request.currentPassword(), request.newPassword());
        return ApiResponse.ok();
    }
}
