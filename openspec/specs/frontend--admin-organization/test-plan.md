# frontend--admin-organization Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 组织维护人员字段统一使用职工树

#### Scenario: 团队成员候选仍受限制

- Test/check:
  - [X] pandora_actions/test/admin/organization/admin_department_membership_test.dart::团队成员候选只来自部门成员，且排除高位人员
  - [X] pandora_actions/test/admin/organization/organization_people_lookup_repository_test.dart::管理端按账号搜索，回填部门后仍保留账号并遵守候选交集
- Assertion scope: 组织表单排除无部门、未知身份及高位人员；目录端口账号查询受 allowedPersonIds 交集限制，不返回被排除员工。
- Coverage note: 表单首例未在职工树实际进入其他部门再尝试选入不合格人员，候选交集单测与跨部门 UI 组合覆盖有别。

#### Scenario: 清空可选负责人

- Test/check:
  - [X] pandora_actions/test/admin/organization/organization_empty_picker_test.dart::空候选显示字段说明、禁用选择且可清空已有可选负责人
- Assertion scope: 有初始负责人但无候选时，移除标签后不再有 InputChip，保存回调得到空 leader 字符串。
- Coverage note: 未直接覆盖树内确认空选择/改选后取消仍保留甲的返回合同；本用例仅覆盖表单草稿清空与提交回调。

#### Scenario: 管理端按账号搜索

- Test/check:
  - [X] pandora_actions/test/admin/organization/organization_people_lookup_repository_test.dart::管理端按账号搜索，回填部门后仍保留账号并遵守候选交集
- Assertion scope: 部门回填保留 engineer.alpha 账号，大小写/首尾空白搜索找到 id17 及原账号，候选交集排除后搜索为空。
- Coverage note: 未覆盖树界面确认前后的草稿回写与取消；仓库单测不证明 UI 提交流程。

#### Scenario: 空候选不能进入选择

- Test/check:
  - [X] pandora_actions/test/admin/organization/organization_empty_picker_test.dart::空候选显示字段说明、禁用选择且可清空已有可选负责人
- Assertion scope: 显示字段 emptyMessage、不显示更换筛选误导，选择按钮 onPressed 为 null、点击不打开 PeopleLookupPage；仍可移除旧标签且保存空负责人。
