/**
 * 请求接入层。
 *
 * <p>职责：接入请求、校验参数、调用 {@code services}、组装响应。
 *
 * <p>业务入口只调用 {@code Service}，不直接调用 {@code Module} 或
 * {@code repositories}，不判定资源权限或散列密码。
 * 请求与响应形状归 {@code requests}，不直接暴露 {@code schema} 中的实体。
 *
 * <p>跨切面的 Web 关注点（如全局异常处理）也归本层。
 *
 * <p>见 openspec/specs/standard--backend-server-foundation/spec.md。
 */
package com.pandora.server.controller;
