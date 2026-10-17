package com.pandora.server.services;

import com.pandora.server.services.PermissionEvaluator.UserFact;

/**
 * 当前操作者的来源。
 *
 * <p><b>⚠️ 这是一处显式接缝。</b>登录、会话与凭据校验属 {@code backend--user}，尚未实现，
 * 而组织三模块的每个写操作都必须先知道「操作者是谁」。因此这里把身份来源抽成一个接口，
 * 由本变更提供一个临时实现（见 {@code HeaderCurrentOperatorProvider}），
 * 认证链路落地后替换实现即可，服务层代码不动。
 *
 * <p>返回的是权限判定需要的 {@link UserFact}：用户标识与职位都来自服务端用户存储，
 * 不接受客户端自报。取不到身份时抛 {@code UNAUTHENTICATED}，与
 * 「已认证但无权」的 {@code FORBIDDEN} 保持可区分。
 */
public interface CurrentOperatorProvider {

    /** 当前请求的操作者；取不到时抛 {@code UNAUTHENTICATED}。 */
    UserFact currentOperator();
}
