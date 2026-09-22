package com.pandora.server.controller;

import com.pandora.server.schema.ApiResponse;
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
 * <p>见 openspec/changes/bootstrap-scaffold/specs/server-foundation/spec.md。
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
     * 入参的取值不在既定的取值集合内 —— 例如职称、职位名、任务状态这类由
     * {@code schema} 里的枚举 {@code of(...)} 查找的字符串。
     *
     * <p>它是<b>请求的问题，不是服务端出了故障</b>：客户端送了一个规格里不存在的
     * 取值，应当得到 400。此前没有这个处理器，异常落到兜底那个，客户端拿到的是
     * 500 —— 状态码把「你送错了」说成了「我坏了」。
     *
     * <p>只认这一个异常类型，兜底的 500 语义不变 —— 其余未预期的运行时异常
     * 照旧返回 500。
     *
     * <p>消息原样回给客户端：这些消息说的就是「哪个取值不在集合内」，例如
     * 「职称网格中没有该名称: 中级工程师」，不含堆栈、类名或内部路径。
     */
    @ExceptionHandler(IllegalArgumentException.class)
    public ResponseEntity<ApiResponse<Void>> handleIllegalArgument(IllegalArgumentException ex) {
        log.warn("入参取值非法: {}", ex.getMessage());
        return ResponseEntity.badRequest()
                .body(ApiResponse.fail("BAD_REQUEST", ex.getMessage()));
    }

    /** 请求的资源不存在 —— 不回显内部路径细节。 */
    @ExceptionHandler(NoResourceFoundException.class)
    public ResponseEntity<ApiResponse<Void>> handleNotFound(NoResourceFoundException ex) {
        log.warn("资源不存在: {}", ex.getMessage());
        return ResponseEntity.status(HttpStatus.NOT_FOUND)
                .body(ApiResponse.fail("NOT_FOUND", "请求的资源不存在"));
    }

    /**
     * 业务异常 —— 由业务层抛出，语义与状态码在抛出点就已经定好。
     *
     * <p>必须显式接住：兜底那个 {@code Exception} 处理器会把它们变成 500，
     * 而 403 / 404 / 409 / 502 各自的语义是客户端要用的。
     *
     * <p>只记一行 warn，不打堆栈 —— 业务异常是预期的分支，不是故障。
     */
    @ExceptionHandler(ApiException.class)
    public ResponseEntity<ApiResponse<Void>> handleApi(ApiException ex) {
        log.warn("业务异常 {}: {}", ex.code(), ex.getMessage());
        return ResponseEntity.status(ex.status())
                .body(ApiResponse.fail(ex.code(), ex.getMessage()));
    }

    /** 兜底 —— 记录完整堆栈，对外只给通用信息。 */
    @ExceptionHandler(Exception.class)
    public ResponseEntity<ApiResponse<Void>> handleUnexpected(Exception ex) {
        log.error("未预期的异常", ex);
        return ResponseEntity.status(HttpStatus.INTERNAL_SERVER_ERROR)
                .body(ApiResponse.fail("INTERNAL_ERROR", "服务内部错误"));
    }
}
