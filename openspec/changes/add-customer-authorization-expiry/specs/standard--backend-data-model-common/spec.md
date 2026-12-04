# Spec Delta

## MODIFIED Requirements

### Requirement: 实体与关系只做逻辑删除并保留历史

业务实体与关系 SHALL 只逻辑删除，MUST NOT 物理删除；物理删除仅限两类窄例外：customer_membership 当前关系按客户+会员直接删除；customer_user 仅在 revoke_at 非空且 now >= revoke_at 时由自动到期清理按行删除。手工撤销及任何非到期 customer_user 路径 MUST NOT 物理删除；customer_task、task_user 或其它实体 MUST NOT 物理删除。旧 user_department/user_team 按既有一次性退役例外；任务逻辑删除等同完成且保留负责人、关联和顺序；评论禁删；数据访问层不得提供其它通用、批量或全表物理删除。

#### Scenario: 删除即标记

- **WHEN** 按业务规格合法删除或停用任一业务实体或关系
- **THEN** 按该实体的业务合同处理：任务进入已完成且保留负责人、关联和个人顺序，不设置独立删除标记；其他允许停用的实体才置失效，记录仍在存储中；部门归档不删除任务或业务历史，只清空本部门任务的 `task_user.display_order`

#### Scenario: 数据访问层仅保留窄删除

- **WHEN** 检查数据访问层暴露的接口
- **THEN** 不存在针对业务实体表或 `task_user` 的通用物理删除方法；显式移除也只置失效；客户当前会员关系只按客户+会员组合物理删除；customer_user 只提供带 `revoke_at IS NOT NULL AND revoke_at <= now` 条件的到期删除，不提供按主键、按组合或批量的通用删除

#### Scenario: 显式手动关系行物理移除

- **WHEN** 授权操作者显式手动移除一条有效的 `task_user` 任务关联
- **THEN** 关系行被置失效并保留，用户与任务实体保留；不存在业务实体物理移除路径

#### Scenario: 客户当前会员关系物理删除

- **WHEN** 创始人按客户与会员定义移除一条当前会员关系
- **THEN** 该 `customer_membership` 行按唯一组合物理删除，不写停用标记、合同或历史；同一客户的其他会员关系、客户与会员定义不变

#### Scenario: 自动失效不是物理删除

- **WHEN** 离职、团队停用、部门归档、组织移动或客户授权人工撤销触发行失效
- **THEN** 任务关联、通知收件关系与历史行按各自合同保留；任务负责人顺延也不新增/删除普通任务关联；部门归档仅清空本部门任务的 `display_order`，保留关系行/`disabled`；客户授权人工撤销只写 `disabled_at`

#### Scenario: 客户授权自动到期物理删除

- **WHEN** customer_user 的 revoke_at 非空且 now >= revoke_at，且该行此前可能已被人工撤销
- **THEN** 自动到期清理按行物理删除该 customer_user；不因 `disabled_at` 非空跳过，不删除客户、任务关联、通知或其它实体

#### Scenario: 客户授权非到期路径仍保留

- **WHEN** 人工撤销 customer_user、读取到期关系或执行任何非自动到期清理的授权写操作
- **THEN** 不物理删除该关系；人工撤销只写 `disabled_at`，读取不写库，唯一组合和行事实保持到自动到期清理

#### Scenario: 旧归属表退役是模型退役例外

- **WHEN** 迁移完成旧 `user_department`/`user_team` 行导出、异常裁决和单值字段回填
- **THEN** 两张旧表允许被 `DROP`，其历史只保留在 `business_audit_log`；业务实体、任务关联、通知与任务版本不被物理删除

`user_department`、`user_team` 是退出目标模型的旧归属关系，不属于需保留的业务实体：其历史行 SHALL 在一次性前向迁移中先导出到既有 `business_audit_log` 审计通道，再以 `DROP TABLE` 退役；该 DROP 是模型退役例外，不得解释为业务实体物理删除，也不得在运行时保留旧表、旧关系行或双读双写。

#### Scenario: 评论无逻辑删除回退

- **WHEN** 检查任务或日志评论的接口、客户端、服务和服务仓储实体
- **THEN** 不提供删除、停用或恢复方法，公共逻辑删除约定不为禁删评论新增能力；旧 disabled 仅作不可写历史数据过滤标记
