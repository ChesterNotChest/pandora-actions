# A 实现与接入说明

本目录是远程 A 分工的唯一活动规划。昨日 `implement-organization-personnel-backend` 中的重复规划已删除。其旧审查和旧测试结果不适用于本版。

## 组织和人员接口

- 单值权威：`app_user.department_id/team_id`。负责人权威：部门、团队的 `leader_id`；任命派生角色，不接受资料编辑角色。新建普通人员固定员工。
- `PUT/DELETE /api/users/{id}/department`：请求体 `{departmentId}` / 无 请求体；PUT 固定落部门直属普通栈，清团队及全部领导槽。
- `PUT/DELETE /api/users/{id}/team`：请求体 `{teamId}` / 无 请求体；PUT 同步部门并落普通栈，DELETE 保留部门；空团队的部门负责人不被误降任。
- `PUT/DELETE /api/departments/{id}/leader`、`PUT/DELETE /api/teams/{id}/leader`：请求体 `{userId}` / 无 请求体。源、目标范围均需授权，允许合法调任。
- `POST /api/users/{id}/restore`：管理员办理；回员工池、撤销旧会话、保留原密码、不发新密码。离职保留历史归属，但不提供有效成员或 hier 事实。
- `GET /api/users?departmentId=...&teamId=...` 查询有效当前成员；`pool=true` 查询普通候选池，不能同时筛选组织。历史用户资料可以读取，但不暴露失效归属为有效成员。
- 资料、创建/改名请求携带旧角色/归属/leader 字段，即使 null 也拒绝并指明字段；团队改属 deptId 按规格返回 403 FORBIDDEN；旧关系路由返回 404，无别名。

写入先取得组织写门闩，再按用户→部门→团队升序锁定并重读；所有状态成员都参与组织删除清理。部门删除不写 task/task_user/通知/版本；团队删除只清团队层。

## B/C 必须接入的边界

`OrganizationResourceRepairPort` 由 C 实现，必须加入当前事务。参数 `userIds/departmentIds/archivedDepartmentIds` 是受影响及排除上下文，不是归档任务修正指令。实际变化一次调用，完整目标相同时不调用；失败必须向上传播并回滚 A 的组织事实。

C 依次执行负责人顺延、审核资格、通知收件关系。普通 task 查询入口 排除归档但仍可读取已完成；C 的候选过滤另行排除已完成。禁止调用管理员归档 查询入口，禁止归档任务数据、历史、通知或管理员关联补写。部门删除引起的人事变化仍需修正其他有效资源与日志。缺 C 组件 整体装配失败，不提供空实现。

事实查询直接读取本模块仓储，不经组织写服务，避免 C 接入后的循环依赖。C 不得持有任务锁后反向申请组织门闩；B/C 需共同确认一致锁序。

B 提供 V50：消费任务部门裁决，建立非空任务部门/负责人，并移除 `task.disabled`。A 不补一个假的 V50，也不新增 V51 或 notification eligibility 列。缺 V50 时 V52 在 DROP 前失败；本分支尚不能单独作为完整发布版本。

## 离线迁移顺序

1. 维护窗口关闭所有业务写入，备份库并固定待发布版本。禁止应用和预检并行写入。
2. 离线 `OrganizationMigrationCli baseline` 仅在尚未完成 V48 时重放既有迁移。无 Flyway 历史的非空库拒绝自动收养；V48 已完成则跳过，不做降级或自动 repair。
3. 安装 `pandora_server/scripts/legacy-affiliation-requirements.txt`，运行 `legacy-affiliation-preflight.py --decisions <文件>`。连接参数只取 `DB_HOST/DB_PORT/DB_USER/DB_PASSWORD/DB_NAME`。脚本输出库存统计和可定位问题；不输出口令、证件或人员资料。
4. 异常裁决文件是对象，例如：

```json
{
  "USER:101": {"action":"USE_TEAM","id":11,"leader":true,"decided_by":"操作人标识","decided_at":"2026-11-22T10:00:00+08:00","note":"已核对团队任命"},
  "TASK:201": {"action":"USE_DEPARTMENT","id":10,"decided_by":"操作人标识","decided_at":"2026-11-22T10:00:00+08:00","note":"业务确认历史任务部门"}
}
```

用户支持 `USE_DEPARTMENT/USE_TEAM/CLEAR/BLOCK`；任务只支持 `USE_DEPARTMENT/BLOCK`。孤儿旧关系或负责人使用 `ORPHAN:<userId>` 明确 CLEAR/BLOCK。全部手工裁决要求身份、带时区时间和说明；未知键拒绝。无歧义事实可标 AUTO，异常不自动择一。未裁决/BLOCK/导出失败退出非零，发布停止。

5. 预检全量旧行导出到既有审计，系统 actor 固定 0/数据迁移/SYSTEM；不创建系统用户。导出账本按源表/行幂等。`legacy_affiliation_decision` 保存来源和规范化目标/槽位，`legacy_task_department_decision` 保存任务候选部门，供 V49/V50 使用。
6. 离线 `OrganizationMigrationCli migrate` 执行 V49、B 的 V50、V52。V52 检查导出完整、裁决和用户不变量、任务非空与旧 disabled 列退出、实际归属与裁决一致，然后删旧表、置 retired 标记，最后清理临时裁决和账本。旧行历史保留在审计。
7. DDL 失败保持应用关闭，核对日志及数据库实际阶段；由运维审阅后处理 Flyway 失败记录，再前向续迁，不自动 repair/checksum，不重建已删旧表，不回退旧模型。持久化源快照及账本支持只删了一张旧表时的恢复。
8. 应用启动再次校验旧表已不存在、迁移标记、用户列及 B 任务列/约束；缺任一契约禁止开放。Jenkins 已按离线顺序接入，但此前及本轮均未执行部署。

## 测试源与尚未执行的工作

前轮按用户要求未运行测试；本轮PR复审只做相关定向回归，不运行全量测试。测试代码编译与测试执行是两件事；未启动 Spring、MySQL 或迁移工具进行验收。test-plan 保持 计划或待确认，不将编译或旧运行结果记成通过。

- `OrganizationPersonnelContractTest`：归属、任命、源目标范围、角色限制、离职复职保密码、幂等、排除上下文、缺 C 装配失败。
- `OrganizationPersonnelSqliteTest`：实际独立事务、写门闩、并发分配、C/会话故障回滚、成员查询。
- `OrganizationPersonnelHttpTest/OrganizationPersonnelJsonTest`：新请求严格字段和旧路由 404。
- `OrganizationSubordinateSqliteTest`：日志相关下级范围读取单值归属。
- `OrganizationMigrationMysqlTest`：隔离库空基线、未裁决阻断、导出幂等、部分 DROP 恢复；B 夹具 只证明 A 门禁，不代表 B 实现正确。
- `scripts/ci/tests/test_organization_migration.py`：纯预检等价类、元数据、异常、裁决冲突及部署顺序。

旧关系模型专用测试随实体/路由退役；其普通栈、槽位、锁序和生命周期语义迁入上述套件。不能把删除旧测试当成覆盖已补齐：test-plan 已替换旧方法定位，279 个场景均保留具体断言范围及不足，其中6个Java方法为本轮新增源码，已补入投影、分配、权限和回滚断言，不能把定位存在视为完整执行验收；完整断言覆盖、实际执行及 B/C/D/E 联合验收保留在 tasks 第 4 组。跨域历史测试只更新 A 的请求/归属夹具，不改 B 的任务权限预期来迎合旧实现。

获准后的示例检查（前轮未执行；本轮仅选取复审相关定向检查）：

```powershell
cd pandora_server
mvn -Dtest=OrganizationPersonnelContractTest,OrganizationPersonnelHttpTest,OrganizationPersonnelJsonTest,OrganizationPersonnelSqliteTest,OrganizationSubordinateSqliteTest,OrganizationSchemaReadinessTest test
# 仅专用隔离 MySQL 环境，严禁业务库：
$env:ORGANIZATION_MIGRATION_TEST='true'
mvn -Dtest=OrganizationMigrationMysqlTest test
cd ..
python -m unittest scripts.ci.tests.test_organization_migration scripts.ci.tests.test_deployment_contract
```

测试和联合验收未完成，不归档为完成、不声称可上线。其他用户本地文件不属于本次提交范围。

本轮补齐：空团队命令锁后检查角色/残留槽；有权显式分配可覆盖空部门、悬空或停用组织引用并释放旧槽；有效来源的角色/槽矛盾及任命资格仍按原约束拒绝；停用组织残留负责人槽纳入迁移具名裁决。资料保存不触发组织修正、重置持久化失败无口令响应的回归源码已补。仅完成源码/测试源码编译及文档结构检查，未执行测试、应用、迁移或部署。

## PR复审后的候选池接入

候选池与部门成员返回当前有效归属投影，原始失效字段读取时不写回。部门为空、不存在或停用者进全局池；有效部门内的失效团队显示在部门普通栈。显式分配按有效来源授权，释放旧负责人槽并覆盖目标普通成员状态，角色员工；没有有效团队不得取得团队长源维护权。任命命令仍执行原资格校验，不把重新分配解释为任命放宽。

此前关于“悬空组织永远冲突”的解释作废，以本段和新增规格场景为准。迁移清理顺序严格统一为：校验与导出、裁决完成，回填通过，删除两张旧表，持久化退役标记，最后清临时裁决和账本。旧部门归属关系条款在同步主规格时作为整体退役处理，不保留与单值归属并行的旧多值规则。

旧读前对账实现 `RelationReadGate.reconcileBeforeRead` 及控制器调用已退役；此处仅列代码定位，正式规格只描述纯读行为。此次复审只执行定向回归，不运行全量测试、数据库迁移或部署。
