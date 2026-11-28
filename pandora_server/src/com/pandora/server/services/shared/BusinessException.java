package com.pandora.server.services.shared;

import com.pandora.server.services.*;

import java.util.Map;

/** 可预期业务失败，只承载对外安全信息。 */
public final class BusinessException extends RuntimeException {
    private final String code;
    private final int status;
    private final Map<String, String> fields;

    public BusinessException(String code, int status, String message) {
        this(code, status, message, Map.of());
    }

    public BusinessException(String code, int status, String message, Map<String, String> fields) {
        super(message);
        this.code = code;
        this.status = status;
        this.fields = Map.copyOf(fields);
    }

    public String code() { return code; }
    public int status() { return status; }
    public Map<String, String> fields() { return fields; }

    public static BusinessException forbidden() {
        return new BusinessException("FORBIDDEN", 403, "无权限执行此操作");
    }

    public static BusinessException notFound() {
        return new BusinessException("NOT_FOUND", 404, "请求的资源不存在");
    }

    public static BusinessException conflict() {
        return new BusinessException("STATE_CONFLICT", 409, "当前状态不允许此操作，请刷新后重试");
    }

    public static BusinessException invalid(String field, String message) {
        return new BusinessException("VALIDATION_FAILED", 400, "请求参数校验失败", Map.of(field, message));
    }

    /**
     * 管理端准入被拒（含职位被降级）。
     *
     * <p>仍使用稳定的 {@code FORBIDDEN} 错误码；额外字段是给客户端识别
     * 「这是准入结论，不是普通业务权限不足」的标记。普通业务 403 不带它，
     * 因而客户端能准确区分「清管理端登录态」与「保留会话」。
     */
    public static BusinessException adminAdmissionDenied() {
        return adminAdmissionDenied("管理端准入已失效，请重新登录");
    }

    /**
     * 管理端准入被拒，允许登录入口给出更贴近场景的文案。
     *
     * @param message 对外安全文案，不得包含目标资料
     */
    public static BusinessException adminAdmissionDenied(String message) {
        return new BusinessException("FORBIDDEN", 403, message,
                Map.of("adminAdmission", "DENIED"));
    }
}
