package com.pandora.server.controller;

import com.pandora.server.schema.ApiResponse;
import com.pandora.server.schema.User;
import com.pandora.server.schema.UserDtos;
import com.pandora.server.services.UserService;
import jakarta.validation.Valid;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestAttribute;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * 「我的」页面 —— 个人资料、修改入口与统计数据。
 *
 * <p>对应 {@code profile} 的四条要求：陈列头像、标识信息与职称；提供修改入口；
 * 统计以日志条为口径（贡献热力图 + 工作量）；统计随数据变化。
 */
@RestController
@RequestMapping("/api/profile")
public class ProfileController {

    private final UserService userService;

    public ProfileController(UserService userService) {
        this.userService = userService;
    }

    @GetMapping
    public ApiResponse<UserDtos.ProfileView> profile(
            @RequestAttribute(AuthInterceptor.CURRENT_USER) User user) {
        return ApiResponse.ok(userService.profileOf(user));
    }

    @PutMapping
    public ApiResponse<UserDtos.ProfileView> update(
            @RequestAttribute(AuthInterceptor.CURRENT_USER) User user,
            @Valid @RequestBody UserDtos.UpdateProfileRequest req) {
        return ApiResponse.ok(userService.updateProfile(user, req));
    }

    /** 统计：贡献热力图与工作量。每次都现算，故不会呈现过期数值。 */
    @GetMapping("/stats")
    public ApiResponse<UserDtos.ProfileStats> stats(
            @RequestAttribute(AuthInterceptor.CURRENT_USER) User user) {
        return ApiResponse.ok(userService.statsOf(user));
    }
}
