package com.pandora.server.services.shared;

import com.pandora.server.services.*;

/**
 * 用户模块与报告模块使用的业务错误族。
 *
 * <p>错误码与 HTTP 状态的对应见 {@code standard--backend-server-foundation}；
 * 本类只是把这些取值收在一处，<b>不新增错误码</b>，也不改变抛出点的语义。
 * 异常类型统一用 {@link BusinessException} —— 全系统只有这一个可预期失败的
 * 承载类型，集中异常处理只认它。
 */
public final class ApiErrors {

    private ApiErrors() {
        // 静态工厂容器，不实例化。
    }

    /** 凭据无效或口令核验失败。对外文案不区分是哪种凭据问题。 */
    public static BusinessException unauthenticated() {
        return new BusinessException("UNAUTHENTICATED", 401, "登录信息无效或已过期");
    }

    /** 目标对象不存在。 */
    public static BusinessException notFound(String message) {
        return new BusinessException("NOT_FOUND", 404, message);
    }

    /** 版本冲突，含「过时的生成结果」。 */
    public static BusinessException stateConflict(String message) {
        return new BusinessException("STATE_CONFLICT", 409, message);
    }

    /** 外部大模型上游失败：未配置、超时、报错或输出不合格。 */
    public static BusinessException upstreamFailed(String message) {
        return new BusinessException("AI_UPSTREAM_FAILED", 502, message);
    }

    /** 持久化或内部结构失败。 */
    public static BusinessException internalError(String message) {
        return new BusinessException("INTERNAL_ERROR", 500, message);
    }
}
