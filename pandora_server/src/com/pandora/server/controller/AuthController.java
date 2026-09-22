package com.pandora.server.controller;

import com.pandora.server.schema.ApiResponse;
import com.pandora.server.schema.AuthDtos;
import com.pandora.server.schema.User;
import com.pandora.server.services.AuthService;
import com.pandora.server.services.OrgService;
import com.pandora.server.services.ViewAssembler;
import jakarta.validation.Valid;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestAttribute;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * 认证接口。
 *
 * <p>本接口是<b>唯一</b>不要求登录的业务接口 —— 登录本身当然不能要求先登录。
 * 放行范围写在 {@link WebConfig} 的白名单里。
 *
 * <p>没有注册接口，将来也不会有：{@code scope-boundaries} 定死了本系统只面向
 * 组织内部人员，不提供对外自助注册。
 */
@RestController
@RequestMapping("/api/auth")
public class AuthController {

    private final AuthService authService;
    private final OrgService orgService;
    private final ViewAssembler assembler;

    public AuthController(AuthService authService, OrgService orgService, ViewAssembler assembler) {
        this.authService = authService;
        this.orgService = orgService;
        this.assembler = assembler;
    }

    @PostMapping("/login")
    public ApiResponse<AuthDtos.LoginResponse> login(@Valid @RequestBody AuthDtos.LoginRequest req) {
        String token = authService.login(req.username(), req.password());
        User user = authService.resolve(token).orElseThrow();
        return ApiResponse.ok(new AuthDtos.LoginResponse(token, currentUser(user)));
    }

    /** 当前登录者。客户端启动时用它校验本地令牌是否仍然有效。 */
    @GetMapping("/me")
    public ApiResponse<AuthDtos.CurrentUser> me(@RequestAttribute(AuthInterceptor.CURRENT_USER) User user) {
        return ApiResponse.ok(currentUser(user));
    }

    private AuthDtos.CurrentUser currentUser(User user) {
        return assembler.toCurrentUser(
                user,
                orgService.departmentRefsOf(user.getId()),
                orgService.teamRefsOf(user.getId()));
    }
}
