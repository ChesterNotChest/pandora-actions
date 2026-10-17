package com.pandora.server.services;

import com.pandora.server.repositories.UserRepository;
import com.pandora.server.schema.User;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import java.util.Optional;

/**
 * 开发用身份解析：直接读请求头，不做任何凭据校验。
 *
 * <p><b>这是空壳，不是认证。</b>没有令牌、没有会话、没有过期与撤销 ——
 * 能在请求头里写一个登录名，就能以那个人的身份调用接口。它只让两个模块在
 * 认证模块就位前能联调；生产环境必须由认证模块提供实现替换本类。
 *
 * <p>身份来源：请求头 {@code X-Dev-Username}，缺省取
 * {@code pandora.dev-principal.username}。两处都没有则视为未认证（401）。
 * <b>不自动建账号</b> —— 建账号是人员录入的事，不该由身份解析顺手做掉；
 * 目标账号不存在或已离职时同样视为未认证。
 */
@Component
public class DevPrincipalResolver implements PrincipalResolver {

    /** 开发期指定身份的请求头。 */
    public static final String HEADER = "X-Dev-Username";

    private final UserRepository userRepository;
    private final String defaultUsername;

    public DevPrincipalResolver(UserRepository userRepository,
                                @Value("${pandora.dev-principal.username:}") String defaultUsername) {
        this.userRepository = userRepository;
        this.defaultUsername = defaultUsername;
    }

    @Override
    public Optional<User> resolve(HttpServletRequest request) {
        String header = request.getHeader(HEADER);
        String username = header == null || header.isBlank() ? defaultUsername : header;
        if (username == null || username.isBlank()) {
            return Optional.empty();
        }
        return userRepository.findByUsername(username.trim()).filter(User::isActive);
    }
}
