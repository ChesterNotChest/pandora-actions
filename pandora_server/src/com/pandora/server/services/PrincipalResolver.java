package com.pandora.server.services;

import com.pandora.server.schema.User;
import jakarta.servlet.http.HttpServletRequest;

import java.util.Optional;

/**
 * 当前身份解析：把一次请求换成一个服务端用户。
 *
 * <p><b>本分支只接一个空壳。</b>登录、凭据、会话、频控属于认证模块，不由
 * 用户与报告两个模块实现；它们只依赖本接口。认证模块就位后提供实现替换
 * {@link DevPrincipalResolver}，控制器与拦截器一行不用改。
 *
 * <p>接口刻意只有「你是谁」这一个问题：能做什么不在这里判，见 {@link AccessPolicy}。
 */
public interface PrincipalResolver {

    /**
     * 解析本次请求的发起人。
     *
     * @param request 当前请求
     * @return 解析到且在岗时返回该用户；解析不到返回空（由拦截器转成未认证）
     */
    Optional<User> resolve(HttpServletRequest request);
}
