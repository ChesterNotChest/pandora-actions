# backend--tag-target Specification

## Purpose

定义标签到任务或个人日志的多对多标记关系，涵盖目标类型、编辑资格、重复操作与所选顺序。该顺序决定任务的标签颜色，必须在保存、刷新、跨设备和并发操作后保持可解释且一致的行为。

## Requirements

### Requirement: 标记关系以类型区分目标并保持唯一
系统 SHALL 新增 `tag_target` 表，至少保存 `tag_id`、`target_type`、`target_id`、持久化选择顺序及逻辑删除状态。目标类型 SHALL 仅为 `TASK`、`JOURNAL`；同一目标与标签 SHALL 至多有一条有效关系，允许一个目标有多个不同标签。标记 SHALL 仅引用有效标签和已保存且未删除的目标。

#### Scenario: 重复添加
- **WHEN** 同一用户或并发用户重复添加同一目标的同一标签
- **THEN** 至多存在一条有效关系，重复添加不改变原先选择顺序

### Requirement: 标记写入遵循目标的完整编辑资格
已登录用户 SHALL 可查看其可见任务或日志的标签；增删标记 SHALL 同时满足目标当前编辑权限和业务状态前提，不仅检查角色矩阵。管理员、创始人、部门老总、团队长和员工均遵守该条件。历史日志、已关闭任务及未保存目标 SHALL 不允许标记写入；无权写入者仍可按目标查看规则阅读标签。标记写入 SHALL NOT 改写原文、任务状态、关联人或触发 AI 报告。

#### Scenario: 查看不等于标记资格
- **WHEN** 用户可查看任务但无编辑资格，或尝试标记历史日志、已关闭任务
- **THEN** 不改变关系；权限不足返回 `FORBIDDEN`，业务状态不允许返回 `STATE_CONFLICT`

### Requirement: 第一个所选标签决定任务颜色
系统 SHALL 按成功添加的先后持久化各目标的标签顺序，读取 SHALL 依该顺序返回有效标签。任务色 SHALL 始终取最早仍有效标签的颜色，不按标签 id、名称、颜色或客户端当前排序推断；不提供主标签选择和手动排序能力。移除后重新添加的标签 SHALL 排到当前有效标签末尾；移除首个后顺延，全部移除后使用默认中性色。并发添加不同标签 SHALL 形成确定的服务端提交序列。

#### Scenario: 移除与重新添加
- **WHEN** 按 A、B 顺序标记任务，随后移除 A 再添加 A
- **THEN** 有效顺序为 B、A，任务色由 B 决定，刷新和其他设备读取结果相同

### Requirement: 标记接口返回完整有序结果
系统 SHALL 提供 `GET /api/targets/{targetType}/{targetId}/tags`、`PUT /api/targets/{targetType}/{targetId}/tags/{tagId}` 和 `DELETE /api/targets/{targetType}/{targetId}/tags/{tagId}`，复用统一响应和错误码。PUT SHALL 表示幂等添加，DELETE SHALL 表示幂等移除；成功写入 SHALL 返回该目标当前有效标签的有序列表。标签不存在或已删除返回 `NOT_FOUND`，目标校验沿用对应资源规则。任务列表、主页和日历所需摘要以及任务、日志详情 SHALL 能读取有序标签及首标签颜色，不要求前端逐目标额外请求才能着色。

#### Scenario: 重复移除不重排
- **WHEN** 用户重复移除已无效标记
- **THEN** 操作成功，其他标记保持顺序，不重新标记、不改动业务目标

### Requirement: 客户端读取真实标记编辑资格
系统 SHALL 提供 `GET /api/targets/{targetType}/{targetId}/tag-editable`，在核验目标查看权限后返回是否满足该目标当前完整标记编辑资格。无查看资格或目标不存在 SHALL 仍按目标错误合同拒绝，不用 false 暴露无权目标；仅有查看资格但不能编辑或业务状态不允许时 SHALL 返回 false。客户端 SHALL 不凭职位名猜测标记写权限，写接口仍独立重新校验。

#### Scenario: 只读目标不出现标记编辑
- **WHEN** 有查看资格的用户打开历史日志或已关闭任务
- **THEN** 资格接口返回 false，页面只展示标签；直接调用写接口仍被拒绝
