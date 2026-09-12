/**
 * 请求接入层。
 *
 * <p>职责：接入请求、校验参数、调用 {@code services}、组装响应。
 *
 * <p>本层<b>不写业务逻辑</b>，也<b>不直接访问 repositories</b>。
 *
 * <p>跨切面的 Web 关注点（如全局异常处理）也归本层。
 */
package com.pandora.server.controller;
