# Spec Delta

## RENAMED Requirements

- FROM: ### Requirement: 实体只做逻辑删除，`user_team` 关系行按窄接口物理删除
- TO: ### Requirement: 实体与关系只做逻辑删除并保留历史

## ADDED Requirements

### Requirement: 通知收件关系保留历史且资格按当前事实派生
通知—人员关系 SHALL 沿用既有唯一多对多关系及 `readAt`、个人 `deletedAt`，不新增持久化有效资格字段、资格索引或对应加列迁移。当前可见资格由资源当前查看权、事件细筛、在职及本人存在且未个人删除的关系派生；关系保留不授予当前访问权。`readAt` 只表达本人的已读状态，未读为当前可见集合中该字段为空的记录。明确写事务可为新合格者补齐缺失关系，不物理删除历史行、不把权限失效写成个人删除、不改写既有读态；查询不得补建关系。部门归档不刷新关系，查询因普通任务 getter 排除目标而自然不可见。资格恢复 MUST NOT 复活个人删除。

#### Scenario: 资格失效保留历史
- **WHEN** 非归档资源的组织/任务写事务使收件人不再符合事件候选或资源查看规则，并执行收件关系刷新
- **THEN** 其历史关系、`readAt` 与个人 `deletedAt` 不变，当前请求按资源权限或事件细筛排除该关系，不另写资格字段

#### Scenario: 资格恢复不复活个人删除
- **WHEN** 用户重新符合资格但曾手动删除该通知
- **THEN** 个人 `deletedAt` 保留，该关系不重新进入当前可见集合；不得清空删除时间或另插重复关系绕过个人删除

### Requirement: 任务归属字段非空且单值
任务表 SHALL 持久化 `department_id` 与 `responsible_user_id` 为非空引用；每项任务只有一个当前负责人和一个所属部门。负责人 MUST 由创建初始或未完成且未归档期间的系统顺延写入，MUST NOT 由普通编辑、关联人或客户端直接改写；任务所属部门创建后不可变，不限制部门实体名称的合法修改。已完成任务的负责人固定，允许其后离职或调离，非空且引用存在约束不变。任务历史版本 MAY 保留空归属以便审计旧版本，但不得作为当前任务事实或恢复来源。

#### Scenario: 任务当前归属非空
- **WHEN** 检查任一可上线任务的持久化记录
- **THEN** 其 `department_id` 与 `responsible_user_id` 均非空且引用真实记录，不出现无部门或无负责人任务

#### Scenario: 负责人只由系统顺延改写
- **WHEN** 普通编辑、关联写入、审核或客户端请求尝试改任务负责人
- **THEN** 整单返回 400 `VALIDATION_FAILED`，其它字段也不写入；负责人只在创建初始或未完成且未归档的系统顺延事务中写入，已完成不可改写，任务版本不得被当作当前负责人来源

#### Scenario: 历史版本不约束当前事实
- **WHEN** 读取旧任务版本或恢复快照
- **THEN** 版本中的空部门/负责人或缺字段只作历史审计，不被应用到当前任务，也不通过读取触发顺延

## MODIFIED Requirements

### Requirement: 实体与关系只做逻辑删除并保留历史
对业务规格允许删除或停用的实体，数据表 SHALL 只允许逻辑删除（以 `DISABLED` 一类标记表达），MUST NOT 做物理删除。用户、部门、团队、通知、任务版本、`task_user` 等业务实体/关系行 SHALL 按各自业务合同保留或逻辑失效，MUST NOT 提供物理删除窄接口。任务逻辑删除 SHALL 等同进入已完成，不设置独立删除标记，不因此停用关联或清空个人顺序；已完成负责人固定，不接受编辑或系统顺延。`user_department`、`user_team` 是退出目标模型的旧归属关系，不属于需保留的业务实体：其历史行 SHALL 在一次性前向迁移中先导出到既有 `business_audit_log` 审计通道，再以 `DROP TABLE` 退役；该 DROP 是模型退役例外，不得解释为业务实体物理删除，也不得在运行时保留旧表、旧关系行或双读双写。数据访问层 MUST NOT 提供针对业务实体的按主键、批量或全表物理删除能力；评论仍按 `backend--comment` 为不可删除记录。

#### Scenario: 删除即标记
- **WHEN** 按业务规格合法删除或停用任一业务实体或关系
- **THEN** 按该实体的业务合同处理：任务进入已完成且保留负责人、关联和个人顺序，不设置独立删除标记；其他允许停用的实体才置失效，记录仍在存储中；部门归档不删除任务或业务历史

#### Scenario: 数据访问层仅保留窄删除
- **WHEN** 检查数据访问层暴露的接口
- **THEN** 不存在针对业务实体表或 `task_user` 的物理删除方法；显式移除也只置失效

#### Scenario: 显式手动关系行物理移除
- **WHEN** 授权操作者显式手动移除一条有效的 `task_user` 任务关联
- **THEN** 关系行被置失效并保留，用户与任务实体保留；不存在业务实体物理移除路径

#### Scenario: 自动失效不是物理删除
- **WHEN** 离职、团队停用、部门归档或组织移动触发行失效
- **THEN** 任务关联、通知收件关系与历史行按各自合同保留；任务负责人顺延也不新增/删除普通任务关联

#### Scenario: 旧归属表退役是模型退役例外
- **WHEN** 迁移完成旧 `user_department`/`user_team` 行导出、异常裁决和单值字段回填
- **THEN** 两张旧表允许被 `DROP`，其历史只保留在 `business_audit_log`；业务实体、任务关联、通知与任务版本不被物理删除

#### Scenario: 评论无逻辑删除回退
- **WHEN** 检查任务或日志评论的接口、客户端、服务和服务仓储实体
- **THEN** 不提供删除、停用或恢复方法，公共逻辑删除约定不为禁删评论新增能力；旧 disabled 仅作不可写历史数据过滤标记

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

### Requirement: 目标 schema 与契约启动校验
应用启动 SHALL 校验目标 schema 契约：`app_user.department_id/team_id`、`task.department_id/responsible_user_id` 等新列存在且类型/可空性符合；通知沿用既有收件关系、读态与个人删除字段，不要求新增资格列；`user_department`/`user_team` 表 MUST NOT 存在；旧模型仓储/控制器/OpenAPI operation/生成客户端入口 MUST NOT 被装配或注册。任一校验失败 SHALL 阻止启动并报告明确 schema/contract 错误，MUST NOT 以空值、旧表、旧路由或 fallback 继续服务。该检查只读，不自动修复或迁移。

目标 schema MUST NOT 存在 `task.disabled`，该列由新前向迁移直接删除；其他实体及 `task_user.disabled` 不受本次退役影响。

#### Scenario: 任务删除列不属于目标 schema
- **WHEN** 检查迁移后的任务表、实体及运行时契约
- **THEN** `task.disabled` 不存在，Task 无对应字段或方法，任务删除接口未注册；其他实体与任务关联自身的失效字段不被本次退役误删

#### Scenario: 新列缺失阻止启动
- **WHEN** 启动时缺少任一目标列
- **THEN** 启动失败并报告缺失列，不开放业务接口

#### Scenario: 旧表存在阻止启动
- **WHEN** 启动时仍存在 `user_department` 或 `user_team`
- **THEN** 启动失败并报告模型未退役，不注册旧路由、不读取旧表

#### Scenario: 旧契约入口未注册
- **WHEN** 检查运行时路由、OpenAPI 与生成客户端
- **THEN** 旧 `/api/user-departments`、`/api/users/{userId}/teams`、团队成员写接口及其 operation 不存在；旧客户端调用返回 404，不被别名或 fallback 接管

#### Scenario: 校验只读
- **WHEN** 启动校验发现异常
- **THEN** 只报告并停止启动，不修改 schema、不回填字段、不触发任务/通知修正

### Requirement: 任务归档仅由部门逻辑删除派生
任务归档 SHALL 严格等价于所属部门被逻辑删除；任务状态仍表示原业务状态，与归档独立。MUST NOT 为任务新增 archived、archive_status、archived_at、disabled 或其他独立归档存储字段，也 MUST NOT 新增归档管理员 task_user 关系或来源列。部门和团队已有的逻辑删除字段继续表达各自组织事实；仅团队删除不归档部门任务。

#### Scenario: 归档无任务写入及独立字段
- **WHEN** 检查目标 schema 并执行部门逻辑删除
- **THEN** 任务归档完全由 task.department_id 指向的部门删除事实派生，不增加归档列，不写 task 或 task_user；其他组织逻辑删除字段保留

#### Scenario: 完成与归档独立
- **WHEN** 有效部门存在已完成任务，或已删除部门存在原状态为进行中、待审核、待验收及已完成的任务
- **THEN** 前者仅已完成而未归档，后者均为归档且状态保持原值；归档不强制完成，完成也不触发归档
