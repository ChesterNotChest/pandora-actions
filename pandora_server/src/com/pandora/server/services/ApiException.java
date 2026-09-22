package com.pandora.server.services;

import org.springframework.http.HttpStatus;

/**
 * 业务异常的公共形状。
 *
 * <p>放在 {@code services} 包而非新开一个包：{@code server-foundation} 约定的
 * 五个平级子目录是 {@code controller / services / repositories / schema / tests}，
 * 没有第六个位置可放，而异常是业务层抛出的东西，归 {@code services} 最自然。
 *
 * <p>每个异常自带 HTTP 状态与机器可读错误码 —— 由抛出点决定语义，
 * 而不是由 {@code GlobalExceptionHandler} 猜。
 */
public class ApiException extends RuntimeException {

    private final HttpStatus status;
    private final String code;

    protected ApiException(HttpStatus status, String code, String message) {
        super(message);
        this.status = status;
        this.code = code;
    }

    public HttpStatus status() {
        return status;
    }

    public String code() {
        return code;
    }

    /** 403 —— 权限矩阵判定不放行。 */
    public static ApiException forbidden(String message) {
        return new ApiException(HttpStatus.FORBIDDEN, "FORBIDDEN", message);
    }

    /** 404 —— 目标不存在，或存在但对该用户不可见（不区分，避免泄露存在性）。 */
    public static ApiException notFound(String message) {
        return new ApiException(HttpStatus.NOT_FOUND, "NOT_FOUND", message);
    }

    /** 400 —— 请求本身不合法。 */
    public static ApiException badRequest(String message) {
        return new ApiException(HttpStatus.BAD_REQUEST, "BAD_REQUEST", message);
    }

    /** 401 —— 未登录或令牌无效。 */
    public static ApiException unauthorized(String message) {
        return new ApiException(HttpStatus.UNAUTHORIZED, "UNAUTHORIZED", message);
    }

    /** 409 —— 与既有状态冲突，例如同一人同一天已有日志。 */
    public static ApiException conflict(String message) {
        return new ApiException(HttpStatus.CONFLICT, "CONFLICT", message);
    }

    /**
     * 502 —— <b>外部依赖失败，且不允许降级</b>。
     *
     * <p>专门给 AI 链路用：{@code ai-insight} 要求「外部分析服务不可用时
     * 系统 SHALL 抛出异常，SHALL NOT 提供降级结果」。用 502 而不是 500，
     * 是为了让运维一眼看出「是上游模型服务的问题，不是本服务崩了」。
     */
    public static ApiException upstreamFailed(String message) {
        return new ApiException(HttpStatus.BAD_GATEWAY, "AI_UPSTREAM_FAILED", message);
    }
}
