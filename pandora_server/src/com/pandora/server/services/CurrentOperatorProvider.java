package com.pandora.server.services;

/**
 * 当前操作者的来源。
 *
 * <p><b>⚠️ 这是一处显式接缝。</b>登录、会话与凭据校验属 {@code backend--user}，尚未实现，
 * 而组织三模块的每个写操作都必须先知道「操作者是谁」。因此这里把身份来源抽成一个接口，
 * 由本变更提供一个临时实现（见 {@code HeaderCurrentOperatorProvider}），
 * 认证链路落地后替换实现即可，服务层代码不动。
 *
 * <p>不选「没有身份就默认放行」的做法：那会让 {@code FORBIDDEN} 分支永远不触发，
 * 权限判定就成了一段装饰。取不到身份时抛 {@code UNAUTHENTICATED}，与
 * 「已认证但无权」的 {@code FORBIDDEN} 保持可区分。
 *
 * <p>见 {@code QUESTIONS.md}。
 */
public interface CurrentOperatorProvider {

    /**
     * 取得当前操作者。
     *
     * @return 操作者身份与职位
     * @throws com.pandora.server.requests.BusinessException 无法确定身份时，code 为 {@code UNAUTHENTICATED}
     */
    Operator currentOperator();
}
