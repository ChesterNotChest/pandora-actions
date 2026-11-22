# Spec Delta

## ADDED Requirements

### Requirement: 旧归属模型一次性退役与审计导出
`user_department`/`user_team` SHALL 只通过一次性前向迁移退役：迁移前 SHALL 由 Flyway 之前的预检工具导出全部旧行到 `business_audit_log`（目标 `DEPARTMENT`/`TEAM`、关联 `USER`、动作 `LEGACY_AFFILIATION_EXPORT`，快照含旧状态/disabled 与时间），并把多部门、多团队、团队部门不一致、负责人槽不匹配和任务无唯一部门写入临时裁决表；每条异常 MUST 有明确裁决，未裁决、`BLOCK` 或导出失败时预检 MUST 以非零退出，MUST NOT 进入 Flyway。预检通过后才允许 V49/V50 写单值字段、收紧约束，V52 成功后才允许 `DROP TABLE`。旧模型、仓储、服务、控制器、DTO、OpenAPI、生成客户端、测试、种子和文档引用 MUST 全部删除，禁止 alias、fallback、双读双写、开关回退或静默忽略。迁移失败或目标 schema 仍含旧表时应用 MUST NOT 启动/开放。

#### Scenario: 预检未裁决不进入 Flyway
- **WHEN** 预检工具发现异常且裁决表存在未裁决或 `BLOCK` 行
- **THEN** 预检退出非零，部署脚本不执行 Flyway；补齐裁决并重跑通过后才允许迁移

#### Scenario: 系统迁移 actor 审计可读
- **WHEN** 读取 `LEGACY_AFFILIATION_EXPORT` 审计记录
- **THEN** DTO 返回 `actorUserId=0`、`actorName='数据迁移'`、`actorPosition='SYSTEM'`，审计 UI 显示该快照名称/职位且不按真实用户查询；0 只是系统迁移 actor，不是账户、不参与登录/权限/组织/任务，部门管理与职级权限不因此扩展

#### Scenario: 导出成功后才删表
- **WHEN** 旧归属行全部导出到审计且审计写入成功
- **THEN** 才允许继续单值回填与删表；任一行导出失败则不进入 DDL

#### Scenario: 异常未裁决中止
- **WHEN** 存在多条旧部门/团队、无唯一任务部门、团队部门不一致或负责人槽不匹配且无裁决
- **THEN** 迁移在收紧约束前失败，输出可定位清单，不自动择一、不静默降级

#### Scenario: 裁决应用后退役
- **WHEN** 每条异常有且仅有一个明确裁决且校验通过
- **THEN** 单值字段写入、旧表导出、旧表删除、旧代码引用移除在同一发布序列完成

#### Scenario: 半模型不开放
- **WHEN** 迁移中 DDL、回填或删表任一步失败
- **THEN** 应用启动检查失败，不提供旧表读取、双写补偿或兼容开关

#### Scenario: 空库先建立不可变迁移基线
- **WHEN** 目标数据库为空，尚无业务表、旧归属表或 Flyway 历史
- **THEN** 部署流程在不开放应用的情况下先重放既有不可变迁移至 V48，再运行预检与 V49 至 V52；空集合导出成功且无须虚构裁决或创始人任务，最终旧表不存在、新 schema 合法，才允许启动应用

#### Scenario: 中断后只向前恢复
- **WHEN** V49 至 V52 中途失败，已有部分新列，或 V52 已删除一张旧表而另一张尚在
- **THEN** 保持应用关闭，预检按持久化导出审计、裁决与 Flyway 阶段识别已完成步骤，校验剩余事实并幂等续跑未完成的前向步骤；不要求重建已删除旧表、不重复导出审计、不恢复旧代码或双读双写，全部目标校验通过后才开放
