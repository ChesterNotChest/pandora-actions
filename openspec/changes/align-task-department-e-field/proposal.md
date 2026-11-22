# Proposal

## Capabilities

### Modified Capabilities

- `frontend--field-task-detail`：只读部门与当前负责人、维护主体操作、唯一审核人/自审、冻结与归档只读、创建 `departmentId` 与旧负责人字段拒绝。
- `frontend--field-task-overview`：我的任务按当前负责人/有效关联、归档排除。
- `frontend--field-notification`：当前有效收件集合、旧审核人移出、顺延/刷新后的展示、归档不触发通知、访问沿用现有权限。
- `frontend--people-lookup`：单值组织展示、候选池在职人员、历史多归属不读取、同页去重、无旧关系接口。
