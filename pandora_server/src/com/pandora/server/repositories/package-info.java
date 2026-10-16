/**
 * 数据访问层。
 *
 * <p>使用 Spring Data JPA。本层<b>只负责数据存取</b>，不含业务规则 ——
 * 「哪些数据该被取」属于 {@code services} 的职责。
 *
 * <p>每张业务实体表或关联表各自对应一个仓储文件，以领域的 PascalCase 名
 * 加 {@code Repository} 命名；不合并多张表的访问。基础设施基类与
 * {@code package-info} 不受单表文件约束。
 *
 * <p>密码的散列转换与持久化按用户模块的合同集中在仓储同一入口，业务权限判定归服务层。
 *
 * <p>见 openspec/specs/standard--backend-data-access/spec.md；密码合同见
 * openspec/specs/backend--user/spec.md。
 */
package com.pandora.server.repositories;
