package com.pandora.server.controller;

import com.pandora.server.requests.ApiResponse;
import com.pandora.server.requests.BusinessException;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.http.converter.HttpMessageNotReadableException;
import org.springframework.validation.FieldError;
import org.springframework.web.bind.MethodArgumentNotValidException;
import org.springframework.web.bind.MissingServletRequestParameterException;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import org.springframework.web.method.annotation.MethodArgumentTypeMismatchException;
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
     * 服务层判定出的业务失败 —— 按错误族映射到 HTTP 语义。
     *
     * <p>服务层抛 {@link BusinessException} 而不是直接构造响应，是因为「失败是什么」属于
     * 业务判断，「失败长什么样」属于接口层；把两者分开，错误族映射只有这一处需要维护。
     */
    @ExceptionHandler(BusinessException.class)
    public ResponseEntity<ApiResponse<Void>> handleBusiness(BusinessException ex) {
        if (ex.code().httpStatus().is5xxServerError()) {
            log.error("业务失败(code={}): {}", ex.code(), ex.getMessage(), ex);
        } else {
            log.warn("业务失败(code={}): {}", ex.code(), ex.getMessage());
        }
        return ResponseEntity.status(ex.code().httpStatus())
                .body(ApiResponse.fail(ex.code().name(), ex.getMessage(), ex.fields()));
    }

    /** 路径或查询参数类型不合法 —— 指出是哪个参数，而不是泛泛地报「请求错误」。 */
    @ExceptionHandler(MethodArgumentTypeMismatchException.class)
    public ResponseEntity<ApiResponse<Void>> handleTypeMismatch(MethodArgumentTypeMismatchException ex) {
        Map<String, String> fields = new LinkedHashMap<>();
        fields.put(ex.getName(), "取值格式不合法");
        log.warn("参数类型不合法: {}={}", ex.getName(), ex.getValue());
        return ResponseEntity.badRequest()
                .body(ApiResponse.fail("VALIDATION_FAILED", "请求参数校验失败", fields));
    }

    /** 必需的查询参数缺失 —— 同样指明字段。 */
    @ExceptionHandler(MissingServletRequestParameterException.class)
    public ResponseEntity<ApiResponse<Void>> handleMissingParameter(MissingServletRequestParameterException ex) {
        Map<String, String> fields = new LinkedHashMap<>();
        fields.put(ex.getParameterName(), "该参数不能为空");
        log.warn("缺少请求参数: {}", ex.getParameterName());
        return ResponseEntity.badRequest()
                .body(ApiResponse.fail("VALIDATION_FAILED", "请求参数校验失败", fields));
    }

    /**
     * 请求体无法解析 —— 属于请求形状问题，不是服务故障。
     *
     * <p>若不单独处理，它会落到兜底分支变成 500，把「客户端发错了」报成「服务端坏了」。
     */
    @ExceptionHandler(HttpMessageNotReadableException.class)
    public ResponseEntity<ApiResponse<Void>> handleUnreadableBody(HttpMessageNotReadableException ex) {
        log.warn("请求体无法解析: {}", ex.getMessage());
        return ResponseEntity.badRequest()
                .body(ApiResponse.fail("VALIDATION_FAILED", "请求体格式不合法"));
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
