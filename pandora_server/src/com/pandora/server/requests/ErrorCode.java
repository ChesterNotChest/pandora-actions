package com.pandora.server.requests;

import org.springframework.http.HttpStatus;

/**
 * 稳定错误码族。
 *
 * <p>取值来自 {@code standard--backend-server-foundation} 的统一错误族表：
 * 同一类失败在不同接口使用同一个 code 与同样的 HTTP 语义，接口不得自造 code。
 *
 * <p>本枚举只列出组织三模块可能用到的族。不在此列的族（例如
 * {@code RATE_LIMITED}、{@code AI_UPSTREAM_FAILED}）属于其他模块的失败路径，
 * 未落地前不预先占位。
 */
public enum ErrorCode {

    /** 参数校验失败；必须指明失败字段。 */
    VALIDATION_FAILED(HttpStatus.BAD_REQUEST),

    /** 未认证或凭据无效；与「已认证但无权限」保持可区分。 */
    UNAUTHENTICATED(HttpStatus.UNAUTHORIZED),

    /** 已认证但无权限；与「对象不存在」保持可区分。 */
    FORBIDDEN(HttpStatus.FORBIDDEN),

    /** 对象不存在；不暴露内部细节。 */
    NOT_FOUND(HttpStatus.NOT_FOUND),

    /** 状态或唯一性冲突；说明冲突，不改写数据。 */
    STATE_CONFLICT(HttpStatus.CONFLICT),

    /** 其他依赖或未预期异常；不含堆栈或内部连接信息。 */
    INTERNAL_ERROR(HttpStatus.INTERNAL_SERVER_ERROR);

    private final HttpStatus httpStatus;

    ErrorCode(HttpStatus httpStatus) {
        this.httpStatus = httpStatus;
    }

    public HttpStatus httpStatus() {
        return httpStatus;
    }
}
