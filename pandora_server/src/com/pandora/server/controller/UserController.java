package com.pandora.server.controller;

import com.pandora.server.schema.ApiResponse;
import com.pandora.server.schema.User;
import com.pandora.server.schema.UserDtos;
import com.pandora.server.services.UserService;
import jakarta.validation.Valid;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestAttribute;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

/**
 * 人员管理 —— 以列表形式呈现，覆盖完整的人员生命周期。
 *
 * <p>「离职」走 {@code DELETE} 方法，但它落在实现上是一次<b>逻辑删除</b>：
 * 记录被置为 DISABLED 并保留。方法名用 DELETE 是 REST 的习惯用法，
 * 语义由实现决定 —— 而「不做物理删除」这条约束落在数据访问层，
 * 那里根本没有删除方法可调，所以这里就算想删也删不掉。
 */
@RestController
@RequestMapping("/api/users")
public class UserController {

    private final UserService userService;

    public UserController(UserService userService) {
        this.userService = userService;
    }

    /**
     * 人员列表。
     *
     * @param includeDisabled 是否连同已离职者一并列出，默认为否
     */
    @GetMapping
    public ApiResponse<List<UserDtos.UserSummary>> list(
            @RequestAttribute(AuthInterceptor.CURRENT_USER) User user,
            @RequestParam(defaultValue = "false") boolean includeDisabled) {
        return ApiResponse.ok(userService.list(user, includeDisabled));
    }

    @GetMapping("/{id}")
    public ApiResponse<UserDtos.UserSummary> get(
            @RequestAttribute(AuthInterceptor.CURRENT_USER) User user,
            @PathVariable Long id) {
        return ApiResponse.ok(userService.get(user, id));
    }

    @PostMapping
    public ApiResponse<UserDtos.UserSummary> create(
            @RequestAttribute(AuthInterceptor.CURRENT_USER) User user,
            @Valid @RequestBody UserDtos.CreateUserRequest req) {
        return ApiResponse.ok(userService.create(user, req));
    }

    @PutMapping("/{id}")
    public ApiResponse<UserDtos.UserSummary> update(
            @RequestAttribute(AuthInterceptor.CURRENT_USER) User user,
            @PathVariable Long id,
            @Valid @RequestBody UserDtos.UpdateUserRequest req) {
        return ApiResponse.ok(userService.update(user, id, req));
    }

    /** 离职 —— 置 DISABLED，记录保留。 */
    @DeleteMapping("/{id}")
    public ApiResponse<Void> disable(
            @RequestAttribute(AuthInterceptor.CURRENT_USER) User user,
            @PathVariable Long id) {
        userService.disable(user, id);
        return ApiResponse.ok();
    }

    /** 复职。 */
    @PostMapping("/{id}/enable")
    public ApiResponse<Void> enable(
            @RequestAttribute(AuthInterceptor.CURRENT_USER) User user,
            @PathVariable Long id) {
        userService.enable(user, id);
        return ApiResponse.ok();
    }
}
