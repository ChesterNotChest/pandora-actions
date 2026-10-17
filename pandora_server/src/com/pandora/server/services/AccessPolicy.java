package com.pandora.server.services;

import com.pandora.server.schema.Position;
import com.pandora.server.schema.User;

/**
 * 越权判定：一次访问是否放行。
 *
 * <p><b>本分支只接一个空壳。</b>「职位 × 资源 × 操作」的判定规则属于权限模块
 * （{@code backend--role-permission}），不由用户与报告两个模块实现；它们只
 * 依赖本接口。权限模块就位后提供实现替换 {@link DevAccessPolicy}，服务层一行
 * 不用改 —— 判定发生的位置先钉在这里，是为了将来替换时不会漏掉调用点。
 *
 * <p>三个方法各对应一类判定，不放行时抛出 {@code FORBIDDEN}，文案不得枚举
 * 无权对象。
 */
public interface AccessPolicy {

    /**
     * 查看是否放行。
     *
     * @param actor          操作者
     * @param ownerId        资源归属人；集合读取这类无主资源传 {@code null}
     * @param ownerPosition  归属人职位；无主资源传 {@code null}
     * @param message        拦截时的对外文案
     */
    void requireView(User actor, Long ownerId, Position ownerPosition, String message);

    /**
     * 增改是否放行。
     *
     * @param actor          操作者
     * @param ownerId        资源归属人
     * @param ownerPosition  归属人职位
     * @param message        拦截时的对外文案
     */
    void requireEdit(User actor, Long ownerId, Position ownerPosition, String message);

    /**
     * 是否为管理员专属动作（录入、离职、重置他人口令）。
     *
     * @param actor   操作者
     * @param message 拦截时的对外文案
     */
    void requireAdministrator(User actor, String message);
}
