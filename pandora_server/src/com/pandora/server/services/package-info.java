/**
 * 业务逻辑层。
 *
 * <p>每个领域由 {@code XxxService} 对控制器提供入口，在公开方法上完成
 * 身份校验、资源权限判定与事务边界。本层通过 {@code repositories} 访问数据，
 * 不感知 HTTP，也不依赖 Web 层的任何类型。
 *
 * <p>复杂实现整体置于同领域的 {@code XxxModule/} 目录（Java 包），不是
 * {@code XxxModule.java} 汇总类。领域目录与 {@code backend--*} 业务规格一一对应；
 * 公共能力放在 {@code shared/}，公共组织事实放在 {@code shared/organization/}。
 * 门面保留入口、事务边界与编排，领域实现不自行开启事务。跨领域直接注入实际
 * 提供能力的实现类；未拆分的简单 Service 兼作实现，不增加集中转发对象。
 *
 * <p>密码的散列转换与持久化遵循用户模块的统一仓储入口约定，服务层不重复散列。
 *
 * <p>见 openspec/specs/standard--backend-server-foundation/spec.md
 * 与 openspec/specs/standard--backend-data-access/spec.md；密码合同见
 * openspec/specs/backend--user/spec.md。
 */
package com.pandora.server.services;
