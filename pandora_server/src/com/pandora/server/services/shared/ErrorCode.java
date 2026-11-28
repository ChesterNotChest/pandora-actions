package com.pandora.server.services.shared;

import com.pandora.server.services.*;

/**
 * 业务失败的稳定错误族。
 *
 * <p>code 与 HTTP 语义的对应由 {@code standard--backend-server-foundation} 定义，
 * 本枚举是它在服务层的表达。<b>HTTP 状态不在这里</b> —— 服务层不感知 HTTP，
 * 由控制层的统一异常处理把 code 映射为状态码与响应体。
 *
 * <p>七类穷尽该标准给出的错误族。业务模块<b>不新增 code</b>：同一类失败在不同接口
 * 必须给出同一个 code，否则客户端的分支处理会随接口而变，而客户端为此要为每个接口
 * 各写一套判断。
 *
 * <p>见 openspec/specs/standard--backend-server-foundation/spec.md 的
 * 「业务失败按统一错误族映射」。
 */
public enum ErrorCode {

    /** 参数校验失败。带字段级说明。 */
    VALIDATION_FAILED,

    /** 未认证或凭据无效。合同见 {@code backend--user}。 */
    UNAUTHENTICATED,

    /** 已认证但无权限。与「不存在」区分，且文案统一、不枚举对象。 */
    FORBIDDEN,

    /** 对象不存在。不暴露内部细节。 */
    NOT_FOUND,

    /** 状态或唯一性冲突。说明冲突，不改写数据。 */
    STATE_CONFLICT,

    /** 过频或触发防护。合同见 {@code backend--user}。 */
    RATE_LIMITED,

    /** 外部 AI 依赖失败。合同见 {@code backend--ai-report}。 */
    AI_UPSTREAM_FAILED,

    /** 其他依赖或未预期异常。不含堆栈或内部连接信息。 */
    INTERNAL_ERROR
}
