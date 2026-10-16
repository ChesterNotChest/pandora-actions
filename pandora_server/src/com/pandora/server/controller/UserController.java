package com.pandora.server.controller;

import com.pandora.server.requests.ApiResponse;
import com.pandora.server.requests.PageResult;
import com.pandora.server.requests.UserDtos;
import com.pandora.server.services.AuthService;
import com.pandora.server.services.UserService;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestAttribute;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/**
 * 人员管理。人员列表、详情、录入、变更、离职与在岗计数。
 *
 * <p>本控制器只接参数、调服务、装响应。<b>权限判定全在 {@code UserService}
 * 里按用户资源权限与管理员限制当场执行</b>，这里不做任何「哪种职位能调哪个
 * 接口」的判断 —— 权限规则只有一处，放在服务层。
 *
 * <p>响应里永远没有口令：唯一的例外是录入与重置完成后的一次性交付，
 * 它只在当次响应里出现一次。
 */
@RestController
@RequestMapping("/api/users")
public class UserController {

    private final UserService userService;
    private final AuthService authService;

    public UserController(UserService userService, AuthService authService) {
        this.userService = userService;
        this.authService = authService;
    }

    /**
     * 人员列表。
     *
     * @param actor  当前身份
     * @param page   页码，从 0 起
     * @param size   页大小
     * @param status 在职状态筛选，缺省为 ENABLED
     */
    @GetMapping
    public ApiResponse<PageResult<UserDtos.Summary>> list(
            @RequestAttribute(AuthInterceptor.AUTHENTICATED_USER) AuthService.AuthenticatedUser actor,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size,
            @RequestParam(required = false) String status) {
        return ApiResponse.ok(userService.list(actor.user(), page, size, status));
    }

    /**
     * 在岗人数。
     *
     * <p>路径比 {@code /{userId}} 更具体，故不会被它抢走。
     *
     * @param actor 当前身份
     */
    @GetMapping("/active-count")
    public ApiResponse<UserDtos.ActiveCount> activeCount(
            @RequestAttribute(AuthInterceptor.AUTHENTICATED_USER) AuthService.AuthenticatedUser actor) {
        return ApiResponse.ok(userService.activeCount(actor.user()));
    }

    /**
     * 人员详情。
     *
     * @param actor  当前身份
     * @param userId 目标用户
     */
    @GetMapping("/{userId}")
    public ApiResponse<UserDtos.Detail> detail(
            @RequestAttribute(AuthInterceptor.AUTHENTICATED_USER) AuthService.AuthenticatedUser actor,
            @PathVariable Long userId) {
        return ApiResponse.ok(userService.detail(actor.user(), userId));
    }

    /**
     * 录入人员。初始密码由系统生成，在本次响应里一次性交付。
     *
     * @param actor   当前身份
     * @param request 录入请求；其中不接受任何密码字段
     */
    @PostMapping
    public ApiResponse<UserDtos.InitialPasswordDelivered> create(
            @RequestAttribute(AuthInterceptor.AUTHENTICATED_USER) AuthService.AuthenticatedUser actor,
            @RequestBody UserDtos.CreateRequest request) {
        return ApiResponse.ok(userService.create(actor.user(), request));
    }

    /**
     * 变更人员资料。
     *
     * @param actor   当前身份
     * @param userId  目标用户
     * @param request 变更请求
     */
    @PutMapping("/{userId}")
    public ApiResponse<UserDtos.Detail> update(
            @RequestAttribute(AuthInterceptor.AUTHENTICATED_USER) AuthService.AuthenticatedUser actor,
            @PathVariable Long userId,
            @RequestBody UserDtos.UpdateRequest request) {
        return ApiResponse.ok(userService.update(actor.user(), userId, request));
    }

    /**
     * 办理离职：置 DISABLED，记录保留。
     *
     * @param actor  当前身份
     * @param userId 目标用户
     */
    @PostMapping("/{userId}/disable")
    public ApiResponse<Void> disable(
            @RequestAttribute(AuthInterceptor.AUTHENTICATED_USER) AuthService.AuthenticatedUser actor,
            @PathVariable Long userId) {
        userService.disable(actor.user(), userId);
        return ApiResponse.ok();
    }

    /**
     * 重置他人密码：独立授权动作，只有管理员可执行。
     *
     * <p>与「变更资料」分开是规格要求 —— 有资料修改权限不等于可以改别人的
     * 口令。新密码由系统生成，只在本次响应里一次性交付。
     *
     * @param actor  当前身份
     * @param userId 目标用户
     */
    @PostMapping("/{userId}/password-reset")
    public ApiResponse<UserDtos.InitialPasswordDelivered> resetPassword(
            @RequestAttribute(AuthInterceptor.AUTHENTICATED_USER) AuthService.AuthenticatedUser actor,
            @PathVariable Long userId) {
        return ApiResponse.ok(authService.resetPassword(actor.user(), userId));
    }
}
