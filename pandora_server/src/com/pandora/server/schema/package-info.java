/**
 * 数据形状层 —— 数据实体、DTO、枚举。
 *
 * <p>本层<b>只描述数据结构</b>，不含业务逻辑，也不含数据访问代码。
 *
 * <p>对外暴露的接口响应一律使用 DTO 而非持久化实体，避免实体字段的增删
 * 直接改变接口返回结构。
 *
 * <p>见 openspec/changes/archive/2026-09-19-bootstrap-scaffold/specs/data-access/spec.md。
 */
package com.pandora.server.schema;
