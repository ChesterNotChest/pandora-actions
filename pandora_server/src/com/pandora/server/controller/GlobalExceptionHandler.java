package com.pandora.server.controller;

import com.pandora.server.requests.ApiResponse;
import com.pandora.server.services.shared.ApiException;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.shared.ErrorCode;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;
import org.springframework.http.converter.HttpMessageNotReadableException;
import org.springframework.dao.ConcurrencyFailureException;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.web.method.annotation.MethodArgumentTypeMismatchException;
import org.springframework.web.bind.MissingServletRequestParameterException;
import org.springframework.http.ResponseEntity;
import org.springframework.validation.FieldError;
import org.springframework.web.bind.MethodArgumentNotValidException;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import org.springframework.web.servlet.resource.NoResourceFoundException;

import java.sql.SQLException;
import java.util.LinkedHashMap;
import java.util.Map;
import com.pandora.server.schema.Team;
import com.pandora.server.requests.UpdateTeamRequest;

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

    /** MySQL 的「重复键」错误码。 */
    private static final int MYSQL_DUPLICATE_ENTRY = 1062;

    @ExceptionHandler(org.springframework.web.HttpRequestMethodNotSupportedException.class)
    public ResponseEntity<ApiResponse<Void>> handleUnsupportedMethod(
            org.springframework.web.HttpRequestMethodNotSupportedException ex) {
        return ResponseEntity.status(HttpStatus.METHOD_NOT_ALLOWED).body(
                ApiResponse.fail("VALIDATION_FAILED", "请求方法不受支持", Map.of("method", "请求方法无效")));
    }

    @ExceptionHandler(HttpMessageNotReadableException.class)
    public ResponseEntity<ApiResponse<Void>> handleUnreadable(HttpMessageNotReadableException ex) {
        for(Throwable cause=ex;cause!=null;cause=cause.getCause()) {
            if(cause instanceof tools.jackson.databind.exc.UnrecognizedPropertyException unknown) {
                // Team ownership is immutable: an attempted reassignment is forbidden,
                // not an accepted legacy field or a new DTO write path.
                if (unknown.getReferringClass() == com.pandora.server.requests.UpdateTeamRequest.class
                        && "deptId".equals(unknown.getPropertyName())) {
                    return handleBusiness(BusinessException.forbidden());
                }
                return ResponseEntity.badRequest().body(ApiResponse.fail("VALIDATION_FAILED",
                        "请求参数校验失败",Map.of(unknown.getPropertyName(),"不允许写入此字段")));
            }
        }
        return ResponseEntity.badRequest().body(ApiResponse.fail("VALIDATION_FAILED",
                "请求参数校验失败", Map.of("body", "请求体格式或字段取值无效")));
    }

    @ExceptionHandler(MethodArgumentTypeMismatchException.class)
    public ResponseEntity<ApiResponse<Void>> handleTypeMismatch(MethodArgumentTypeMismatchException ex) {
        return ResponseEntity.badRequest().body(ApiResponse.fail("VALIDATION_FAILED",
                "请求参数校验失败", Map.of(ex.getName(), "字段取值格式无效")));
    }

    @ExceptionHandler(MissingServletRequestParameterException.class)
    public ResponseEntity<ApiResponse<Void>> handleMissingParameter(MissingServletRequestParameterException ex) {
        return ResponseEntity.badRequest().body(ApiResponse.fail("VALIDATION_FAILED",
                "请求参数校验失败", Map.of(ex.getParameterName(), "缺少必填字段")));
    }

    /** 不支持的请求媒体类型统一为 400 校验失败，不落兜底 500。 */
    @ExceptionHandler(org.springframework.web.HttpMediaTypeNotSupportedException.class)
    public ResponseEntity<ApiResponse<Void>> handleUnsupportedMediaType(
            org.springframework.web.HttpMediaTypeNotSupportedException ex) {
        log.warn("不支持的请求媒体类型: {}", ex.getContentType());
        return ResponseEntity.badRequest().body(ApiResponse.fail(
                "VALIDATION_FAILED", "请求参数校验失败",
                Map.of("contentType", "不支持的请求媒体类型")));
    }

    @ExceptionHandler(ConcurrencyFailureException.class)
    public ResponseEntity<ApiResponse<Void>> handleConcurrency(ConcurrencyFailureException ex) {
        return handleBusiness(BusinessException.conflict());
    }

    /**
     * 唯一键写入冲突 —— 按 409 处理。
     *
     * <p>「先查再写」的预检在并发下会同时通过，落库时才由唯一键挡住；
     * 这时抛的是 {@link DataIntegrityViolationException}，它<b>不是</b>
     * {@link ConcurrencyFailureException}，不映射就会掉进兜底 500。
     *
     * <p>只认重复键（MySQL 1062）：非空、外键、长度这类完整性错误仍按 500
     * 抛出 —— 那是实现缺陷，不该被说成「已经存在」。
     */
    @ExceptionHandler(DataIntegrityViolationException.class)
    public ResponseEntity<ApiResponse<Void>> handleIntegrity(DataIntegrityViolationException ex) {
        if (isDuplicateKey(ex)) {
            log.warn("唯一键冲突: {}", ex.getMostSpecificCause().getMessage());
            return handleBusiness(BusinessException.conflict());
        }
        return handleUnexpected(ex);
    }

    private static boolean isDuplicateKey(DataIntegrityViolationException ex) {
        Throwable cause = ex.getMostSpecificCause();
        if (cause instanceof SQLException sqlException && sqlException.getErrorCode() == MYSQL_DUPLICATE_ENTRY) {
            return true;
        }
        String message = cause.getMessage();
        return message != null && message.contains("Duplicate entry");
    }

    @ExceptionHandler(BusinessException.class)
    public ResponseEntity<ApiResponse<Void>> handleBusiness(BusinessException ex) {
        return ResponseEntity.status(ex.status())
                .body(ApiResponse.fail(ex.code(), ex.getMessage(), ex.fields()));
    }

    /** 请求体参数校验失败 —— 指明具体是哪些字段。 */
    /**
     * multipart 超过传输层上限。头像业务上限是 2 MiB；若请求大到解析器直接拒绝，
     * 也按可校验的字段失败返回 400，而不是掉进兜底 500。
     */
    @ExceptionHandler(org.springframework.web.multipart.MaxUploadSizeExceededException.class)
    public ResponseEntity<ApiResponse<Void>> handleMaxUpload(
            org.springframework.web.multipart.MaxUploadSizeExceededException ex) {
        log.warn("上传文件超过传输层上限");
        return ResponseEntity.badRequest().body(ApiResponse.fail(
                "VALIDATION_FAILED", "请求参数校验失败",
                Map.of("file", "头像不能超过 2 MiB")));
    }

    @ExceptionHandler(org.springframework.web.multipart.support.MissingServletRequestPartException.class)
    public ResponseEntity<ApiResponse<Void>> handleMissingPart(
            org.springframework.web.multipart.support.MissingServletRequestPartException ex) {
        return ResponseEntity.badRequest().body(ApiResponse.fail(
                "VALIDATION_FAILED", "请求参数校验失败",
                Map.of(ex.getRequestPartName(), "请选择图片文件")));
    }

    @ExceptionHandler(org.springframework.web.multipart.MultipartException.class)
    public ResponseEntity<ApiResponse<Void>> handleMultipart(
            org.springframework.web.multipart.MultipartException ex) {
        log.warn("multipart 请求格式无效: {}", ex.getMessage());
        return ResponseEntity.badRequest().body(ApiResponse.fail(
                "VALIDATION_FAILED", "请求参数校验失败",
                Map.of("file", "请使用 multipart/form-data 上传图片")));
    }

    @ExceptionHandler(MethodArgumentNotValidException.class)
    public ResponseEntity<ApiResponse<Void>> handleValidation(MethodArgumentNotValidException ex) {
        Map<String, String> fields = new LinkedHashMap<>();
        for (FieldError fe : ex.getBindingResult().getFieldErrors()) {
            // 仅创建任务的 customerIds 容器错误归并到契约字段；其它资源路径保持不变。
            String field = fe.getField().matches("customerIds\\[\\d+\\]")
                    ? "customerIds" : fe.getField();
            fields.putIfAbsent(field, fe.getDefaultMessage());
        }
        log.warn("参数校验失败: {}", fields);
        return ResponseEntity.badRequest()
                .body(ApiResponse.fail("VALIDATION_FAILED", "请求参数校验失败", fields));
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
    @ExceptionHandler({NoResourceFoundException.class, org.springframework.web.servlet.NoHandlerFoundException.class})
    public ResponseEntity<ApiResponse<Void>> handleNotFound(Exception ex) {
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
