/**
 * 业务逻辑层。
 *
 * <p>每个领域由 {@code XxxService} 对控制器提供入口，在公开方法上完成
 * 身份校验、资源权限判定与事务边界。本层通过 {@code repositories} 访问数据，
 * 不感知 HTTP，也不依赖 Web 层的任何类型。
 *
 * <p>复杂实现可拆至同领域的 {@code XxxModule}；门面保留入口、事务边界与编排，
 * Module 不自行开启事务。跨领域调用对方的实现：有 Module 时调用 Module，
 * 否则调用兼作实现的 Service。
 *
 * <p>密码的散列转换与持久化遵循用户模块的统一仓储入口约定，服务层不重复散列。
 *
 * <p>见 openspec/specs/standard--backend-server-foundation/spec.md
 * 与 openspec/specs/standard--backend-data-access/spec.md；密码合同见
 * openspec/specs/backend--user/spec.md。
 */
package com.pandora.server.services;
