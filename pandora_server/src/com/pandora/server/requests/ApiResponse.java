package com.pandora.server.requests;

import java.util.Map;

/**
 * 统一响应体。成功与失败<b>同构</b> —— 客户端只需要一套解析逻辑。
 *
 * <p>这不是业务实体，是接口层的数据形状，因此没有领域假设。
 *
 * @param success 请求是否成功
 * @param data    数据载荷；一般失败为 null，分阶段操作失败时可保留已提交阶段的独立结果
 * @param error   失败时的错误信息；成功时为 {@code null}
 * @param <T>     数据载荷类型
 */
public record ApiResponse<T>(
        boolean success,
        T data,
        ApiError error
) {

    /**
     * 错误详情。
     *
     * @param code    机器可读的错误码，客户端据此分支处理
     * @param message 面向使用者的提示文案
     * @param fields  字段级校验错误，键为字段名；无字段错误时为空 Map（不为 null）
     */
    public record ApiError(String code, String message, Map<String, String> fields) {
    }

    public static <T> ApiResponse<T> ok(T data) {
        return new ApiResponse<>(true, data, null);
    }

    public static <T> ApiResponse<T> ok() {
        return new ApiResponse<>(true, null, null);
    }

    public static <T> ApiResponse<T> fail(String code, String message) {
        return new ApiResponse<>(false, null, new ApiError(code, message, Map.of()));
    }

    public static <T> ApiResponse<T> fail(String code, String message, Map<String, String> fields) {
        return new ApiResponse<>(false, null, new ApiError(code, message, Map.copyOf(fields)));
    }
}
