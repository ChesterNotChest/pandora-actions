# Spec Delta

## MODIFIED Requirements

### Requirement: 关系候选与分页排序明确

客户用户目录 SHALL 以 userId（UUID 字典序）ASC、id ASC 稳定分页；任务候选与任务客户集合按客户名称 ASC、customer_id（UUID 字典序）ASC。customer_id、task_id、user_id 均为 UUID；非法 UUID MUST 返回 400 `VALIDATION_FAILED`，格式合法但客户/任务/用户不存在 SHALL 按既有 404，无权仍为 403。task-candidates 的 keyword trim 后最多 128 码点，空白不限制，超限返回 VALIDATION_FAILED(keyword)。权限过滤在分页和 count 前完成；任务已绑定候选可标记关联态但不扩大候选范围。

#### Scenario: 解绑后重绑保留唯一行
- **WHEN** 合法操作者绑定、解绑再绑定同一客户任务，并并发重放最后绑定
- **THEN** 复用原关系主键、仅实际重绑更新绑定事实与清失效时间；不重复记录、不改任务版本和审核事实

#### Scenario: 分页补序与候选输入边界
- **WHEN** 同名客户与相同展示名用户跨页，候选 keyword 为 128 与 129 码点
- **THEN** 分页按 UUID 字典序与关系 id 补序且 total 一致；128 可查询，129 字段错误不执行候选查询

#### Scenario: 非法 UUID 与不存在引用
- **WHEN** customer_id、task_id、user_id 或候选/排序参数是数字、短前缀或非 UUID 字符串，或格式合法但引用不存在
- **THEN** 前者返回 400 VALIDATION_FAILED，后者按既有 404/403 语义拒绝；不按 Long、前缀查找或另一资源兜底
