# Tasks

用户明确要求本轮不执行测试。实现任务以源码与交付文档审阅为完成依据，测试执行单独保留；不得沿用旧测试结果。

## 1. 单值组织事实和命令

- [x] 1.1 完成 backend--user「人员列表与详情只暴露单值归属」与 backend--role-permission「任命驱动角色与单一岗位」；审阅 User、事实适配器及 strict JSON 请求源码，维护相关测试源。
- [x] 1.2 完成 backend--user-department/backend--user-team 的分配、移动、回池、同组织降任和旧接口退役；审阅命令事务、源目标授权和原槽释放，维护 HTTP/JSON/并发测试源。
- [x] 1.3 完成 backend--department/backend--team 的任免和删除递归清理；审阅所有状态成员处理与 C 排除上下文，维护回滚及幂等测试源。
- [x] 1.4 修正空 team 命令先锁后校验残留槽/角色，不把脏状态误判幂等；补充 teamRemovalRejectsEmptyFieldWithResidualLeaderSlot 与 teamRemovalRejectsRoleWithoutSlot 源码断言。
- [x] 1.5 按 backend--user「组织任命不得产生多重归属或超限／失效关系不参与判定」落实有权显式命令覆盖无槽员工的失效归属，保留真脏槽拒绝；补 explicitCommandReplacesInactiveAffiliationWithoutSlot。

- [x] 1.6 团队改属字段在严格 JSON 边界返回 403 FORBIDDEN；补无负责人槽不扩大授权、员工团队命令拒绝源码。

## 2. 人事生命周期

- [x] 2.1 完成 backend--user 离职保留、复职回池保密码、会话撤销、身份证重复提示与顶层人事限制；审阅 userLifecycle 对应源码断言。
- [x] 2.2 保持 C 编排为必需事务端口，不提供默认实现；审阅缺适配器失败关闭和异常回滚测试源，不实现 B/C 业务。
- [x] 2.3 补 profileUpdateDoesNotRepairDirtyAffiliation 与 resetPersistenceFailureDoesNotDeliverPassword，分别覆盖失配归属不阻断纯资料保存、重置异常不交付新密码；只编译不执行。

## 3. 一次性迁移和部署

- [x] 3.1 完成 standard--backend-data-model-common「旧归属模型一次性退役与审计导出」预检工具、裁决元数据和完整导出门禁；交付标准路径脚本、测试源、运维文档。
- [x] 3.2 重写 V52 的 V49/V50、任务非空与旧 disabled 列退出门禁；维护 V49、空库基线及前向恢复源码，不改已执行迁移；审阅 isolated MySQL/Python 测试源。
- [x] 3.3 Jenkins 按离线基线、预检、迁移、启动顺序失败关闭；交付跨模块接入及旧测试退役说明。
- [x] 3.4 将停用组织残留领导槽纳入预检异常，具名裁决前不写回；补 Python 停用部门/团队两组回归源。
- [x] 3.5 更新273个场景测试计划，移除已删除定位、限定实际断言和跨域缺口；重新取得Anvil独立规划审查，不以源码编译代替测试执行。

## 4. 后续获准后执行

- [ ] 4.1 运行 test-plan 中 A 单元、HTTP、SQLite 并发/回滚检查，补足全部 planned/unconfirmed 映射；本轮不执行。
- [ ] 4.2 隔离 MySQL 验证空库、裁决阻断、审计幂等、V52 部分 DROP 前向恢复及部署流程；本轮不执行。
- [ ] 4.3 联合 B/C 验证修正事务、任务已完成/归档排除、通知无副作用；D/E 验证生成客户端和展示。保留跨域缺口，不以 mock 代替。

## Workflow follow-up

- 提交仅限本任务文件；测试和跨域验收未完成时不声称可上线，不擅自归档缺口。其他本地修改保留，不推送或创建 PR，除非另获指示。
