package com.pandora.server.services;

import org.springframework.http.HttpStatus;

import java.util.Map;

/**
 * 业务失败。<b>稳定错误码只有一份定义</b>，就在这里。
 *
 * <p>各规格给出的错误表逐行落成这里的静态工厂：一处定义，调用方按语义选
 * 工厂，不自己拼字符串，也不自己挑 HTTP 状态。
 *
 * <p>拦截与缺失必须可区分：{@link #forbidden} 与 {@link #notFound} 是两个
 * 不同的码；不存在也不能退化成 {@code 200} 加空对象。
 */
public class ApiException extends RuntimeException {

    /** 字段或取值非法。 */
    public static final String VALIDATION_FAILED = "VALIDATION_FAILED";

    /** 目标对象不存在。 */
    public static final String NOT_FOUND = "NOT_FOUND";

    /** 已认证但无权。 */
    public static final String FORBIDDEN = "FORBIDDEN";

    /** 未认证：凭据校验失败或会话无效。 */
    public static final String UNAUTHENTICATED = "UNAUTHENTICATED";

    /** 频控 / 防护中。 */
    public static final String RATE_LIMITED = "RATE_LIMITED";

    /** 并发写入与已存版本冲突（含过时结果）。 */
    public static final String STATE_CONFLICT = "STATE_CONFLICT";

    /** 外部大模型上游失败。 */
    public static final String AI_UPSTREAM_FAILED = "AI_UPSTREAM_FAILED";

    /** 持久化或事务失败。 */
    public static final String INTERNAL_ERROR = "INTERNAL_ERROR";

    private final String code;
    private final HttpStatus status;
    private final transient Map<String, String> fields;

    private ApiException(String code, HttpStatus status, String message, Map<String, String> fields) {
        super(message);
        this.code = code;
        this.status = status;
        this.fields = fields == null ? Map.of() : Map.copyOf(fields);
    }

    /**
     * 字段非法。
     *
     * @param fields 字段名到原因的映射
     */
    public static ApiException validation(Map<String, String> fields) {
        return new ApiException(VALIDATION_FAILED, HttpStatus.BAD_REQUEST, "提交的内容不合法", fields);
    }

    /**
     * 单个字段非法。
     *
     * @param field  字段名
     * @param reason 原因
     */
    public static ApiException validation(String field, String reason) {
        return validation(Map.of(field, reason));
    }

    /** 目标对象不存在。 */
    public static ApiException notFound(String message) {
        return new ApiException(NOT_FOUND, HttpStatus.NOT_FOUND, message, null);
    }

    /** 已认证但无权执行。 */
    public static ApiException forbidden(String message) {
        return new ApiException(FORBIDDEN, HttpStatus.FORBIDDEN, message, null);
    }

    /** 未认证。对外文案统一，不说明是哪一种凭据问题。 */
    public static ApiException unauthenticated() {
        return new ApiException(UNAUTHENTICATED, HttpStatus.UNAUTHORIZED, "登录信息无效或已过期", null);
    }

    /** 频控或防护中。 */
    public static ApiException rateLimited(String message) {
        return new ApiException(RATE_LIMITED, HttpStatus.TOO_MANY_REQUESTS, message, null);
    }

    /** 版本冲突，含「过时的生成结果」。 */
    public static ApiException stateConflict(String message) {
        return new ApiException(STATE_CONFLICT, HttpStatus.CONFLICT, message, null);
    }

    /** 外部大模型上游失败。 */
    public static ApiException aiUpstreamFailed(String message) {
        return new ApiException(AI_UPSTREAM_FAILED, HttpStatus.BAD_GATEWAY, message, null);
    }

    /** 持久化 / 事务失败。 */
    public static ApiException internalError(String message) {
        return new ApiException(INTERNAL_ERROR, HttpStatus.INTERNAL_SERVER_ERROR, message, null);
    }

    public String getCode() {
        return code;
    }

    public HttpStatus getStatus() {
        return status;
    }

    public Map<String, String> getFields() {
        return fields;
    }
}
