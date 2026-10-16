/**
 * 持久化数据形状层：实体与枚举。
 *
 * <p>本层<b>只描述数据结构</b>，不含业务逻辑，也不含数据访问代码。
 *
 * <p>每张业务实体表或关联表各自对应一个实体文件，以领域的 PascalCase 名命名。
 * 接口请求、响应 DTO 与统一响应体归 {@code requests}，避免实体字段的增删
 * 直接改变接口契约。
 *
 * <p>见 openspec/specs/standard--backend-data-access/spec.md。
 */
package com.pandora.server.schema;
