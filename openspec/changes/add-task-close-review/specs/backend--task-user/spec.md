## ADDED Requirements

### Requirement: 待关闭任务关联保持且不可替换
待关闭期间系统 SHALL 保留已有任务关联与个人名单顺序，不允许替换关联人；关闭审核通过或驳回均 SHALL NOT 停用关联。

#### Scenario: 待关闭替换关联人
- **WHEN** 有编辑权限的用户请求替换待关闭任务关联人
- **THEN** 返回状态冲突，关联人与顺序保持不变
