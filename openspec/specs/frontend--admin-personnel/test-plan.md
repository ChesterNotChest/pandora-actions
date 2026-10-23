# frontend--admin-personnel 测试覆盖

规格：[spec.md](spec.md)

本台账为本轮新增：只映射本次「年龄替换为身份证号/邮箱/生日、身份字段仅管理员可编辑」涉及的人员管理场景；人员生命周期、归属与密码重置等既有能力不在本表重复。覆盖状态表示断言覆盖，运行结果单列。

## 当前场景映射

| Requirement | Scenario | 覆盖状态 | 测试位置与 nodeid/参数 | 验证范围或缺口 |
|---|---|---|---|---|
| 人员表单登记身份证号邮箱与生日 | 留空提交 | 已覆盖 | [personnel_form_controller_test.dart](../../../pandora_actions/test/admin/personnel/personnel_form_controller_test.dart)::身份证号、邮箱、生日与电话可留空提交，草稿保持未登记 | 三字段留空都允许提交，草稿保持未登记。 |
| 人员表单登记身份证号邮箱与生日 | 列表不出现身份证号 | 部分覆盖 | [admin_personnel_page_test.dart](../../../pandora_actions/test/admin/personnel/admin_personnel_page_test.dart)::管理员以列表看到人员、职位、电话、MBTI 与在职/已离职 | 列表字段闭集有页面断言；未单独构造含身份证号的摘要并逐字断言不渲染。 |
| 身份字段对非管理员只读 | 非管理员看到只读姓名 | 已覆盖 | [admin_personnel_page_test.dart](../../../pandora_actions/test/admin/personnel/admin_personnel_page_test.dart)::非管理员看不到任何写入口，详情只读<br>[personnel_models_test.dart](../../../pandora_actions/test/admin/personnel/personnel_models_test.dart)::身份未知按只读处理 | 非管理员详情只读；身份未知也不授予编辑。 |
| 身份字段对非管理员只读 | 管理员可编辑 | 已覆盖 | [admin_personnel_page_test.dart](../../../pandora_actions/test/admin/personnel/admin_personnel_page_test.dart)::管理员以列表看到人员、职位、电话、MBTI 与在职/已离职<br>[personnel_form_dialog_test.dart](../../../pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart)::姓名/电话/身份证号/邮箱边界错误就近显示且不提交 | 管理员表单可编辑并校验；未单独构造管理员改名/改身份证号的保存端到端。 |
| 人员资料字段校验与错误反馈 | 身份证/邮箱/生日校验 | 已覆盖 | [personnel_form_controller_test.dart](../../../pandora_actions/test/admin/personnel/personnel_form_controller_test.dart)::身份证号形状非法时本地拦截<br>::姓名/电话/身份证号/邮箱/生日超出边界时本地拦截，不调用 repository<br>[personnel_form_dialog_test.dart](../../../pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart)::姓名/电话/身份证号/邮箱边界错误就近显示且不提交 | 本地校验与错误就近显示；未逐项跑未来生日等全部日期参数。 |
| 人员资料可选字段以留空表达清除 | 生日留空保留原生日 | 已覆盖 | [admin_personnel_page_test.dart](../../../pandora_actions/test/admin/personnel/admin_personnel_page_test.dart)::留空电话/MBTI 清除，生日未改时回读保留的原生日 | 生日没有清除控件；未改动时按原值提交并回读，符合不可清空。 |
| 人员资料文本字段按 Unicode 代码点限定边界 | 姓名/电话边界 | 已覆盖 | [personnel_validation_test.dart](../../../pandora_actions/test/admin/personnel/personnel_validation_test.dart)::trim 后最多 64 个 Unicode 代码点<br>::trim 后最多 32 个 Unicode 代码点<br>::不允许换行与控制字符（单行结构检查） | 代码点边界由本地校验断言；未接真实后端。 |

## 最近验证

### 2026-10-23 PR34 重建定向验证（当前）

- 时间：2026-10-23 18:29 +08:00（Asia/Shanghai，本地定向）。
- 版本：`fix/rebuild-better-front-user` 工作树；前端修复 `9d4ada4`，主 spec 同步 `b38438b` 后。
- 主 spec SHA256：`513819114883AADE2C4F594DB4B6A2DF3A98A12C52A733B357C9C32338506A86`。
- 命令与环境：`flutter test --no-pub test/admin/personnel test/api_admin/personnel test/field/profile test/core/ui`；Windows 10，Flutter 3.47.5。
- 结果：517 通过、0 失败、0 跳过；本能力文件包含在该批次内。
- 限制：未运行真实后端端到端；未逐项重跑全部日期参数。
