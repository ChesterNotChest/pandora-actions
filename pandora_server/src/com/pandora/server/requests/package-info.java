/**
 * 接口通讯形状层：请求、响应 DTO 与统一响应体。
 *
 * <p>本层只描述接口契约，不含持久化实体、业务逻辑或数据访问代码。
 * 实体与枚举归 {@code schema}；接口对外使用本层的形状，避免表结构变化
 * 直接改变接口契约。
 *
 * <p>见 openspec/specs/standard--backend-data-access/spec.md。
 */
package com.pandora.server.requests;
