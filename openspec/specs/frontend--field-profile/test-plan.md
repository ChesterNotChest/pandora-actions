# frontend--field-profile 测试覆盖

规格：[spec.md](spec.md)

本台账为本分支增量：只记录 `feat-tag-n-comment` 新增的创始人标签管理入口；覆盖状态表示断言覆盖，运行结果单列。

## 当前场景映射

| Requirement | Scenario | 覆盖状态 | 测试位置与 nodeid/参数 | 验证范围或缺口 |
|---|---|---|---|---|
| 创始人的标签管理入口 | 创始人管理标签 | 部分覆盖 | [tag_management_test.dart](../../../pandora_actions/test/field/annotations/tag_management_test.dart)::根 Navigator 打开标签管理仍保留创始人依赖，不误报无权限<br>[field_profile_page_test.dart](../../../pandora_actions/test/field/profile/field_profile_page_test.dart)（47 项回归） | 共享 `openTagManagement` 路径与真实资料页回归已通过；真实 `ProfileOverviewSection` 入口可见性/返回上下文未单独断言，仍为缺口。 |
| 陈列个人信息 | 身份类字段只读 | 已覆盖 | [field_profile_page_test.dart](../../../pandora_actions/test/field/profile/field_profile_page_test.dart)::呈现头像标识与本人字段，用户标识与职位为只读且无职称字段 | 姓名与身份证号只有只读文本，读屏提示「仅管理员可修改」。 |
| 本人资料表单仅四个可写字段 | 表单仅四个可写字段 | 已覆盖 | [field_profile_page_test.dart](../../../pandora_actions/test/field/profile/field_profile_page_test.dart)::入口进入表单：四个可写字段 + 身份字段与职位只读 + 子页页眉为本人上下文 | 邮箱/电话/MBTI 可写，姓名与身份证号只读；未单独断言提交体不含身份字段的 HTTP 请求。 |
| 本人资料字段校验边界 | 生日边界 | 已覆盖 | [field_profile_page_test.dart](../../../pandora_actions/test/field/profile/field_profile_page_test.dart)::留空电话/邮箱/MBTI 清除，生日未改动时回读保留的原生日 | 生日无效/越界由表单校验；未单独跑所有日期边界参数。 |
| 可选资料字段的清除与保留 | 生日留空保留原生日 | 已覆盖 | [field_profile_page_test.dart](../../../pandora_actions/test/field/profile/field_profile_page_test.dart)::留空电话/邮箱/MBTI 清除，生日未改动时回读保留的原生日 | 生日没有清除入口，未改动时按原值提交并回读；符合不可清空合同。 |

## 最近验证

### 2026-10-23 PR34 重建定向验证（当前）

- 时间：2026-10-23 18:29 +08:00（Asia/Shanghai，本地定向）。
- 版本：`fix/rebuild-better-front-user` 工作树；前端修复 `9d4ada4`，主 spec 同步 `b38438b` 后。
- 主 spec SHA256：`0DD85AE82CD64B7EA7502742F50187AB32DB4CFBA592E16E6127692882D00FB9`。
- 命令与环境：`flutter test --no-pub test/admin/personnel test/api_admin/personnel test/field/profile test/core/ui`；Windows 10，Flutter 3.47.5。
- 结果：517 通过、0 失败、0 跳过；本能力资料页测试包含在该批次内。
- 限制：未运行真实后端端到端；未逐项重跑所有日期边界参数。

## 第5项修复证据（2026-10-23）

- 主 spec SHA256：`8813e5da4bec321c57ec1aecb9654d430edcc95a0f0c95e261b3c50c396b4e20`
- 证据：`tag_management_test.dart` **12/12 通过**（含根 Navigator 依赖/管理员拒绝/A 退出 B 登录旧页不复活）；`field_profile_page_test.dart` **47/47 通过**（入口所在文件回归）。报告 `.cache/fix-founder-tag-permission-report.md`。
- 说明：资料页入口调用已改为 `openTagManagement(context)`；测试覆盖共享入口函数与资料页回归，但尚未单独驱动真实 “我的” 页面点击入口并断言返回上下文的 widget 测试。
- 旧历史 SHA256/运行记录只适用于修复前版本；当前主 spec 未改动。

## 此前验证（历史，修复前）

- 时间：2026-10-23（Asia/Shanghai）。
- 主 spec SHA256：`8813e5da4bec321c57ec1aecb9654d430edcc95a0f0c95e261b3c50c396b4e20`。（历史版本，仅适用于当时验证）
- 本地未运行 `test/field/profile/field_profile_page_test.dart`；本轮定向的 296 项 Flutter 测试不包含本规格新增入口。
- 初始远程 CI：`Regression` run [39786446084](https://github.com/ChesterNotChest/pandora-actions/actions/runs/39786446084)（`e697052`）frontend job 成功；不能据此把上述未覆盖场景改成已覆盖。
- 限制：入口可见性依赖会话职位名，未在真实登录/职位变更场景下验证。


## 最终整合验证（2026-10-23）

- 受测源码：`2d664e96d0ba7dd2a2d6ea52907ab4a5cc278d80`，包含本能力；此后文档提交不改变 Dart 树。
- 完整前端：`flutter test --no-pub -r expanded`，2479 通过、0 失败、0 跳过；`flutter analyze --no-pub` 无问题；受影响 38 个 Dart 文件格式检查 0 changed。
- 前述聚焦计数/历史 SHA 仅适用于各自标注的运行；最终范围与限制见 [verify.md](../../changes/fix-calendar-overlap-and-navigation/verify.md)。

## Current Mapping

### Requirement: 头像选择入口可达与过程反馈

#### Scenario: 头像与按钮均可打开选图

- Test/check:
  - [X] pandora_actions/test/field/profile/profile_avatar_test.dart::avatarAndButtonOpenPicker
  - [X] pandora_actions/test/shared/avatar_picker_test.dart::androidPhotoPickerAndGalleryOptions
- Assertion scope: 两处点击分别启动一次选择，显式按钮高度至少48，未进入资料表单。Android 实现启用 useAndroidPhotoPicker；适配器真实调用 gallery、1024、质量90和关闭元数据并读回字节；非Android不改选择实现。
- Coverage note: 应用侧入口、适配器配置和参数可由测试证明；Android 系统窗口显示与旧系统回退仍需真机验收。

#### Scenario: 等待选择时防重与取消恢复

- Test/check:
  - [X] pandora_actions/test/field/profile/profile_avatar_test.dart::selectionBusyAndCancel
- Assertion scope: 等待选择时显示状态、两处入口禁用，快速重复点击只调用一次；取消无上传无错误，旧头像保持且可再次选择。

#### Scenario: 选图失败明确提示并可重试

- Test/check:
  - [X] pandora_actions/test/field/profile/profile_avatar_test.dart::pickerFailureAndRetry
- Assertion scope: 参数化权限、无系统处理程序、插件缺失、already_active及其他平台异常的安全提示、恢复建议，旧头像不变，重试入口恢复可用。

#### Scenario: 过期选择不上传

- Test/check:
  - [X] pandora_actions/test/field/profile/profile_avatar_test.dart::staleSelectionIsDiscarded
- Assertion scope: 销毁或替换会话后完成选择/异常：无上传、无旧提示、无销毁后状态异常。
