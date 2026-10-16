package com.pandora.server.controller;

import com.pandora.server.requests.ApiResponse;
import com.pandora.server.services.ApiException;
import com.pandora.server.services.ErrorCode;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.http.converter.HttpMessageNotReadableException;
import org.springframework.validation.FieldError;
import org.springframework.web.bind.MethodArgumentNotValidException;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import org.springframework.web.method.annotation.MethodArgumentTypeMismatchException;
import org.springframework.web.servlet.resource.NoResourceFoundException;

import java.util.LinkedHashMap;
import java.util.Map;

/**
 * 全局异常处理。
 *
 * <p>三条不变量：
 * <ol>
 *   <li>任何异常都以 {@link ApiResponse} 的统一结构返回，且响应体中
 *       <b>不含</b>堆栈、异常类名或内部路径</li>
 *   <li>完整堆栈始终写入服务端日志</li>
 *   <li>业务失败的 code 由服务层给出，本类<b>只做 code 到 HTTP 状态的映射</b> ——
 *       服务层不感知 HTTP，HTTP 语义也不散落到各业务模块</li>
 * </ol>
 *
 * <p>见 openspec/specs/standard--backend-server-foundation/spec.md。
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
     * 查询参数类型不符（例如状态取值拼错、页码不是数字）。
     *
     * <p>归入校验失败而不是兜底成内部错误：调用方传错了值，这是<b>请求的问题</b>，
     * 报 500 会让客户端去排查服务端，而实际要改的是它自己。
     * 只回字段名，不回原值。
     */
    @ExceptionHandler(MethodArgumentTypeMismatchException.class)
    public ResponseEntity<ApiResponse<Void>> handleTypeMismatch(MethodArgumentTypeMismatchException ex) {
        log.warn("查询参数类型不符: {}", ex.getName());
        return ResponseEntity.badRequest()
                .body(ApiResponse.fail("VALIDATION_FAILED", "请求参数校验失败",
                        Map.of(ex.getName(), "取值不合法")));
    }

    /**
     * 请求体无法解析（字段类型不符、枚举取值不存在、JSON 语法错误）。
     *
     * <p>同样归入校验失败：不这样处理，它会被兜底分支变成 500，
     * 于是一个拼错的枚举值看起来就像服务端崩了。
     */
    @ExceptionHandler(HttpMessageNotReadableException.class)
    public ResponseEntity<ApiResponse<Void>> handleUnreadableBody(HttpMessageNotReadableException ex) {
        log.warn("请求体无法解析: {}", ex.getMessage());
        return ResponseEntity.badRequest()
                .body(ApiResponse.fail("VALIDATION_FAILED", "请求体无法解析"));
    }

    /**
     * 业务失败：服务层已按统一错误族给出 code，此处只把它映射为 HTTP 语义。
     *
     * <p>无权限的文案由 {@link ApiException#forbidden()} 固定，本类原样透传、不做拼接 ——
     * 任何在此处重新组装 message 的写法，都会重新打开「用错误细节枚举无权对象」的口子。
     */
    @ExceptionHandler(ApiException.class)
    public ResponseEntity<ApiResponse<Void>> handleBusinessFailure(ApiException ex) {
        ErrorCode code = ex.getCode();
        HttpStatus status = httpStatusOf(code);
        if (status.is5xxServerError()) {
            log.error("业务失败 {}", code, ex);
        } else {
            log.warn("业务失败 {}: {}", code, ex.getMessage());
        }
        return ResponseEntity.status(status)
                .body(ApiResponse.fail(code.name(), ex.getMessage(), ex.getFields()));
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

    /**
     * 错误族到 HTTP 语义的映射，取自
     * {@code standard--backend-server-foundation} 的错误族表。
     *
     * <p>写成穷尽的 switch 而不是查表：新增错误族时编译器会在这里报错，
     * 逼人确认它该对应哪个状态码，而不是让新 code 悄悄走到兜底的 500。
     */
    private static HttpStatus httpStatusOf(ErrorCode code) {
        return switch (code) {
            case VALIDATION_FAILED -> HttpStatus.BAD_REQUEST;
            case UNAUTHENTICATED -> HttpStatus.UNAUTHORIZED;
            case FORBIDDEN -> HttpStatus.FORBIDDEN;
            case NOT_FOUND -> HttpStatus.NOT_FOUND;
            case STATE_CONFLICT -> HttpStatus.CONFLICT;
            case RATE_LIMITED -> HttpStatus.TOO_MANY_REQUESTS;
            case AI_UPSTREAM_FAILED -> HttpStatus.BAD_GATEWAY;
            case INTERNAL_ERROR -> HttpStatus.INTERNAL_SERVER_ERROR;
        };
    }
}
