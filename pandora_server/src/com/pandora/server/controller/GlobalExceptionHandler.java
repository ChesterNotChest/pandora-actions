package com.pandora.server.controller;

import com.pandora.server.requests.ApiResponse;
import com.pandora.server.services.ApiException;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.validation.FieldError;
import org.springframework.web.bind.MethodArgumentNotValidException;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import org.springframework.web.servlet.resource.NoResourceFoundException;

import java.util.LinkedHashMap;
import java.util.Map;

/**
 * 全局异常处理。
 *
 * <p>两条不变量：
 * <ol>
 *   <li>任何异常都以 {@link ApiResponse} 的统一结构返回，且响应体中
 *       <b>不含</b>堆栈、异常类名或内部路径</li>
 *   <li>完整堆栈始终写入服务端日志</li>
 * </ol>
 *
 * <p>见 openspec/changes/archive/2026-09-19-bootstrap-scaffold/specs/server-foundation/spec.md。
 */
@RestControllerAdvice
public class GlobalExceptionHandler {

    private static final Logger log = LoggerFactory.getLogger(GlobalExceptionHandler.class);

    /** 请求体参数校验失败 —— 指明具体是哪些字段。 */
    @ExceptionHandler(MethodArgumentNotValidException.class)
    public ResponseEntity<ApiResponse<Void>> handleValidation(MethodArgumentNotValidException ex) {
        Map<String, String> fields = new LinkedHashMap<>();
        for (FieldError fe : ex.getBindingResult().getFieldErrors()) {
            fields.putIfAbsent(fe.getField(), fe.getDefaultMessage());
        }
        log.warn("参数校验失败: {}", fields);
        return ResponseEntity.badRequest()
                .body(ApiResponse.fail("VALIDATION_FAILED", "请求参数校验失败", fields));
    }

    /**
     * 业务失败 —— 稳定错误码从这里出。
     *
     * <p>HTTP 状态与 code 都由抛出方选定，本处理器<b>只做搬运</b>：它不判断
     * 「这个错该算 403 还是 404」——那是业务语义，只有抛出点知道。在这里再
     * 猜一次，等于把一处规则拆成两处。
     */
    @ExceptionHandler(ApiException.class)
    public ResponseEntity<ApiResponse<Void>> handleApiException(ApiException ex) {
        // 4xx 是预期内的业务结果，用 warn；5xx 才是需要追的异常。
        if (ex.getStatus().is5xxServerError()) {
            log.error("业务失败：{} {}", ex.getCode(), ex.getMessage(), ex);
        } else {
            log.warn("业务失败：{} {}", ex.getCode(), ex.getMessage());
        }
        ApiResponse<Void> body = ex.getFields().isEmpty()
                ? ApiResponse.fail(ex.getCode(), ex.getMessage())
                : ApiResponse.fail(ex.getCode(), ex.getMessage(), ex.getFields());
        return ResponseEntity.status(ex.getStatus()).body(body);
    }

    /**
     * 参数取值非法 —— 指名字段。
     *
     * <p>含枚举解析失败（如职位名不在集合内）。这类错误由调用链抛出，
     * 不是 Bean Validation 那一套，故单列一条。
     */
    @ExceptionHandler(IllegalArgumentException.class)
    public ResponseEntity<ApiResponse<Void>> handleIllegalArgument(IllegalArgumentException ex) {
        log.warn("参数取值非法: {}", ex.getMessage());
        return ResponseEntity.badRequest()
                .body(ApiResponse.fail("VALIDATION_FAILED", "请求内容不合法"));
    }

    /** 请求的资源不存在 —— 不回显内部路径细节。 */
    @ExceptionHandler(NoResourceFoundException.class)
    public ResponseEntity<ApiResponse<Void>> handleNotFound(NoResourceFoundException ex) {
        log.warn("资源不存在: {}", ex.getMessage());
        return ResponseEntity.status(HttpStatus.NOT_FOUND)
                .body(ApiResponse.fail("NOT_FOUND", "请求的资源不存在"));
    }

    /** 兜底 —— 记录完整堆栈，对外只给通用信息。 */
    @ExceptionHandler(Exception.class)
    public ResponseEntity<ApiResponse<Void>> handleUnexpected(Exception ex) {
        log.error("未预期的异常", ex);
        return ResponseEntity.status(HttpStatus.INTERNAL_SERVER_ERROR)
                .body(ApiResponse.fail("INTERNAL_ERROR", "服务内部错误"));
    }
}
