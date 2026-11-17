# frontend--admin-goal-archive Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 归档页只展示已归档目标

#### Scenario: 只列已归档

- Test/check:
  - [X] pandora_actions/test/admin/goal_archive/admin_goal_archive_page_test.dart::只列已归档：进行中目标与模拟数据都不出现
  - [X] pandora_actions/test/admin/goal_archive/goal_archive_controller_test.dart::首屏只呈现已归档目标：进行中目标被排除，查询状态恒为已归档
  - [X] pandora_actions/test/api_admin/goal_archive/backend_goal_archive_repository_test.dart::只查询 ARCHIVED，按 last 判末页，空集合是成功
- Assertion scope: 页面只渲染归档行，进行中原文 findsNothing；控制器断言展示项全部为 archived 且查询状态恒为 ARCHIVED；适配器断言请求参数为 `state=ARCHIVED&page=0&size=20`。

#### Scenario: 空列表

- Test/check:
  - [X] pandora_actions/test/admin/goal_archive/admin_goal_archive_page_test.dart::空列表：呈现空态，不填充进行中目标或占位条目
  - [X] pandora_actions/test/admin/goal_archive/goal_archive_controller_test.dart::成功的空集合是空态，不是失败，也不回落到进行中数据
- Assertion scope: 空集合渲染空态且没有占位条目；控制器 phase 为 empty、failure 为 null、hasMore 为 false，空集合不冒充失败。

### Requirement: 归档页只读且不提供恢复

#### Scenario: 无编辑与恢复入口

- Test/check:
  - [X] pandora_actions/test/admin/goal_archive/admin_goal_archive_page_test.dart::只读页面不存在编辑、删除或恢复入口
  - [X] pandora_actions/test/admin/goal_archive/admin_goal_archive_page_test.dart::默认未连接后端：如实失败并提供重试，不显示空态与假数据
- Assertion scope: 遍历全部文本与按钮，断言不存在「编辑/归档/删除/恢复为进行中/移出/上移/下移」等写动作文案，唯一的按钮是刷新与返回。
- Coverage note: 该断言 helper 在成功、空态、失败与刷新四条渲染分支上都被调用。

#### Scenario: 不绕过两态约束

- Test/check:
  - [ ] 覆盖缺口：没有用例断言「经归档页发起状态改回进行中会被拒绝且已归档状态不变」；端口只有 `readArchivedGoals`，但无结构性断言证明没有写方法，也无 403 后状态不变的接口断言。
- Assertion scope: 现只到「界面没有恢复入口」，未覆盖恢复请求被拒绝的 THEN。

### Requirement: 归档查询权限与编辑权限分开

#### Scenario: 只有查看权限也能查看归档

- Test/check:
  - [X] pandora_actions/test/admin/goal_archive/admin_goal_archive_page_test.dart::只有查看放行：按查看准则读取，不要求增改权限
  - [X] pandora_actions/test/admin/goal_archive/goal_archive_controller_test.dart::首屏只呈现已归档目标：进行中目标被排除，查询状态恒为已归档
  - [X] pandora_actions/test/api_admin/goal_archive/backend_goal_archive_repository_test.dart::只查询 ARCHIVED，按 last 判末页，空集合是成功
- Assertion scope: 仅查看权限下读到归档数据且无写动作；查询只带 `state=ARCHIVED`，不附带增改权限前置条件。
- Coverage note: 准入拒绝与查看拒绝分列两条用例，文案不同且互不串用。

#### Scenario: 查询失败不显示虚构数据

- Test/check:
  - [X] pandora_actions/test/admin/goal_archive/admin_goal_archive_page_test.dart::查询失败：显示失败说明，不显示过期或虚构数据
  - [X] pandora_actions/test/admin/goal_archive/admin_goal_archive_page_test.dart::刷新失败：旧归档行消失、如实报失败且不冒充空态，恢复读取可再取到数据
  - [X] pandora_actions/test/admin/goal_archive/goal_archive_controller_test.dart::刷新失败：不展示上一次归档结果（清空 + 失败态），成功刷新后恢复
  - [X] pandora_actions/test/api_admin/goal_archive/backend_goal_archive_repository_test.dart::查看权限拒绝与准入拒绝不冒充空集合
- Assertion scope: 失败时只显示失败说明，旧行与空态都不出现；接口把 403 映射为权限失败而非空集合。

## 缺口汇总

- `不绕过两态约束`：缺少「恢复为进行中的请求被拒绝且状态不变」的断言，以及端口无写方法的结构性断言。
- `无编辑与恢复入口`：`expectNoWriteAffordance` 只覆盖 Text/PaperButton/PaperIconButton 三类控件与固定词表，新增控件类型不会被捕获。
