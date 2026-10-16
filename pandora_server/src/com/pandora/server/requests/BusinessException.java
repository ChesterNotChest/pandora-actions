package com.pandora.server.requests;

import java.util.Map;

/**
 * 可预期的业务失败。
 *
 * <p>服务层用它表达「按错误族映射的失败」，由 {@code GlobalExceptionHandler} 统一转成
 * {@link ApiResponse}。放在 {@code requests/} 而不是 {@code services/}，是因为它描述的是
 * 对外响应的形状（code + message + fields），而不是一条业务规则。
 *
 * <p>message 是面向使用者的文案：不得包含内部细节、路径、SQL 或对象存在性线索。
 */
public class BusinessException extends RuntimeException {

    private final ErrorCode code;

    private final Map<String, String> fields;

    public BusinessException(ErrorCode code, String message) {
        this(code, message, Map.of());
    }

    public BusinessException(ErrorCode code, String message, Map<String, String> fields) {
        super(message);
        this.code = code;
        this.fields = Map.copyOf(fields);
    }

    public ErrorCode code() {
        return code;
    }

    public Map<String, String> fields() {
        return fields;
    }
}
