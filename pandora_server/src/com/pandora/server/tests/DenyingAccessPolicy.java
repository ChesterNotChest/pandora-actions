package com.pandora.server.tests;

import com.pandora.server.schema.Position;
import com.pandora.server.schema.User;
import com.pandora.server.services.AccessPolicy;
import com.pandora.server.services.ApiException;

/**
 * 一律拒绝的越权判定替身。
 *
 * <p>本分支的默认实现是一律放行，于是能验的只剩一件事：<b>服务层是否真的
 * 在调用点问了判定</b>。换成这个替身后，服务层必须如实把拒绝抛出去 ——
 * 权限模块将来换实现时，这条接线仍然成立。
 */
class DenyingAccessPolicy implements AccessPolicy {

    @Override
    public void requireView(User actor, Long ownerId, Position ownerPosition, String message) {
        throw ApiException.forbidden(message);
    }

    @Override
    public void requireEdit(User actor, Long ownerId, Position ownerPosition, String message) {
        throw ApiException.forbidden(message);
    }

    @Override
    public void requireAdministrator(User actor, String message) {
        throw ApiException.forbidden(message);
    }
}
