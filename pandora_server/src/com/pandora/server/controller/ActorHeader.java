package com.pandora.server.controller;

import com.pandora.server.services.ApiException;

/**
 * 当前操作者的临时来源：{@code X-Actor-User-Id} 请求头。
 *
 * <p>正式的当前操作者身份属于 {@code backend--user} 的会话与凭据合同，那一模块
 * 尚未实现。此处先按请求头取操作者，使接口在没有身份模块时也能被调用与联调。
 *
 * <p><b>这个头可以伪造</b>：任何人写一个数字就能自称他人。因此本分支的全部提交
 * 只落在 {@code feat-task}，在替换为 {@code backend--user} 的会话身份之前
 * 不得进入 master。该缺口登记在根目录 {@code QUESTIONS.md} Q-78。
 *
 * <p>缺失与格式不符都归入「未认证」：区分「没能确定你是谁」与「你已认证但无权」，
 * 客户端据此决定是去登录还是提示无权限。
 */
public final class ActorHeader {

    /** 临时身份头名称。 */
    public static final String NAME = "X-Actor-User-Id";

    private ActorHeader() {
    }

    /** 从请求头取操作者标识；缺失或非数字返回 {@code UNAUTHENTICATED}。 */
    public static long actorId(String headerValue) {
        if (headerValue == null || headerValue.isBlank()) {
            throw ApiException.unauthenticated();
        }
        try {
            return Long.parseLong(headerValue.trim());
        } catch (NumberFormatException ex) {
            throw ApiException.unauthenticated();
        }
    }
}
