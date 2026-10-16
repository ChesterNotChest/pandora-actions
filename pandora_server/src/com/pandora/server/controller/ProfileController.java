package com.pandora.server.controller;

import com.pandora.server.requests.ApiResponse;
import com.pandora.server.requests.AuthDtos;
import com.pandora.server.requests.UserDtos;
import com.pandora.server.services.AuthService;
import com.pandora.server.services.ClientAddress;
import com.pandora.server.services.UserService;
import jakarta.servlet.http.HttpServletRequest;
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
    private final AuthService authService;

    public ProfileController(UserService userService, AuthService authService) {
        this.userService = userService;
        this.authService = authService;
    }

    /**
     * 查看本人资料。
     *
     * @param actor 当前身份
     */
    @GetMapping
    public ApiResponse<UserDtos.Detail> self(
            @RequestAttribute(AuthInterceptor.AUTHENTICATED_USER) AuthService.AuthenticatedUser actor) {
        return ApiResponse.ok(userService.detail(actor.user(), actor.user().getId()));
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
            @RequestAttribute(AuthInterceptor.AUTHENTICATED_USER) AuthService.AuthenticatedUser actor,
            @RequestBody UserDtos.SelfUpdateRequest request) {
        return ApiResponse.ok(userService.updateSelf(actor.user(), request));
    }

    /**
     * 修改本人密码。
     *
     * <p>必须带当前口令 —— 这是对操作者本人的一次重认证，仅凭会话凭据不足以
     * 为改密作证。核验失败按登录失败的同一套合同处理（统一结果 + 频控）。
     *
     * @param actor   当前身份
     * @param request 含当前口令与新口令
     * @param http    取来源标识用
     */
    @PutMapping("/password")
    public ApiResponse<Void> changePassword(
            @RequestAttribute(AuthInterceptor.AUTHENTICATED_USER) AuthService.AuthenticatedUser actor,
            @RequestBody AuthDtos.ChangePasswordRequest request,
            HttpServletRequest http) {
        authService.changeOwnPassword(actor.user(), request.currentPassword(), request.newPassword(),
                ClientAddress.of(http));
        return ApiResponse.ok();
    }
}
