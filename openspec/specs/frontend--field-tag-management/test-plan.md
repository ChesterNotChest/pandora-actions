# frontend--field-tag-management Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 创始人在 App 管理共享标签

#### Scenario: 非创始人进入

- Test/check:
  - [X] pandora_actions/test/field/annotations/tag_management_test.dart::非创始人禁止管理，职位变化后立即收起动作
  - [X] pandora_actions/test/field/annotations/tag_management_test.dart::根 Navigator 打开标签管理不扩大权限：管理员仍被拒绝
- Assertion scope: 非创始人或职位变化后入口/列表动作收起；管理员经根 Navigator 仍被拒绝，不因依赖重放放宽客户端门禁。
- Coverage note: 服务端越权由后端测试/权限规则承担；本映射不声称服务端 MySQL 已在本轮运行。

### Requirement: 标签表单直接选择固定十二色

#### Scenario: 弹窗内选色

- Test/check:
  - [X] pandora_actions/test/field/annotations/tag_management_test.dart::创始人在App从十二色创建标签并编辑
  - [X] pandora_actions/test/field/annotations/tag_management_test.dart::创建表单不读取全部颜色，十二色按四列三行直接展示
- Assertion scope: 创建/编辑在原弹窗完成；创建表单渲染 4 列、12 个色块，无旧调色盘/HEX；未选色创建禁用，选色后保存对应色值。
- Coverage note: 未覆盖键盘/1.3 字号下滚动布局；本映射不声称该边界已验证。

#### Scenario: 编辑已有标签

- Test/check:
  - [X] pandora_actions/test/field/annotations/tag_management_test.dart::编辑非预设旧色：改名保留原色，主动选择后替换
- Assertion scope: 编辑旧非预设色时只改名称保留原色；主动选择预设色后才替换保存。

#### Scenario: 取消或保存失败

- Test/check:
  - [X] pandora_actions/test/field/annotations/tag_management_test.dart::保存失败保留表单和颜色，删除必须确认影响
  - [X] pandora_actions/test/field/annotations/tag_management_test.dart::取消创建不保存名称或选色，下次打开重新选择
- Assertion scope: 保存失败保留名称与所选色；空闲取消不保存名称/选色；删除有影响说明并确认。
- Coverage note: 保存中的关闭/重复提交由下一场景覆盖。

#### Scenario: 保存中等待

- Test/check:
  - [X] pandora_actions/test/field/annotations/tag_management_test.dart::保存中点击遮罩或系统返回不关闭，Completer完成后成功只生效一次并刷新父列表
  - [X] pandora_actions/test/field/annotations/tag_management_test.dart::保存中阻断重复提交，失败保留表单和错误可重试，空闲取消不提交
- Assertion scope: 用 Completer 暂停保存；遮罩、系统返回、取消和重复点击均不关闭/不二次提交；成功后只关闭一次并刷新父列表；失败保留名称、颜色和错误且可重试；空闲取消不调用保存。
- Coverage note: 仅组件/widget 级验证；未运行测试，执行交 GitHub Actions。
