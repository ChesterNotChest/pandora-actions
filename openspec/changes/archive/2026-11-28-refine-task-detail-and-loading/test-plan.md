# Test Plan

## frontend--field-task-detail

### Requirement: 身份双卡与标签动作紧凑布局

#### Scenario: 身份卡位于关联人上方
- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::identity cards precede assignees
- Assertion scope: 两种身份、左右顺序、关联人之前、窄屏长姓名及无转交入口。

#### Scenario: 标签与可用动作同卡
- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::tags and available actions share one card
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::一般编辑也以日期选择器修改起止日期，提交走一般编辑而非审核动作
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::确认对话框：取消不产生请求；确认后待验收且不记录完成时间
  - [X] pandora_actions/test/field/task_detail/task_detail_annotation_flow_test.dart::连续添加两个标签只调用标记接口，首标签着色并按服务端状态呈现
- Assertion scope: 标签和按钮同卡，无操作标题；原编辑、验收和标签独立保存路径保持。

#### Scenario: 只读任务保留标签且没有空操作区
- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::read-only task retains tags without action placeholders
- Assertion scope: 只读身份及标签保留，编辑、验收、转交及标签写入均无入口，没有空操作区。

## standard--frontend-visual-style

### Requirement: 共享紧凑卡通动作按钮

#### Scenario: 两种员工主题共用紧凑外观
- Test/check:
  - [X] pandora_actions/test/core/ui/paper_button_cartoon_test.dart::compact cartoon buttons share both employee themes
- Assertion scope: 两主题浅深色、主次外观、44视觉高度、48触点、可读前景及内部反馈。

#### Scenario: 按下焦点与提交状态保持真实交互
- Test/check:
  - [X] pandora_actions/test/core/ui/paper_button_cartoon_test.dart::cartoon button preserves press focus and async exclusion
- Assertion scope: 按压/取消/释放、键盘焦点激活、异步重复触发及成功/失败恢复、禁用不执行。

#### Scenario: 窄屏大字下按钮可操作
- Test/check:
  - [X] pandora_actions/test/core/ui/paper_button_cartoon_test.dart::long cartoon actions fit narrow large text
- Assertion scope: 320宽、1.5倍文字、长名称、无溢出且完整显示动作，保留点击区域。

## 既有加载行为回归

- Test/check:
  - [X] flutter test test/field/home/home_loading_snapshot_test.dart test/field/calendar test/field/daily_plans
- Assertion scope: 请求未完成或刷新中仍有网格及旧条目，没有共享加载浮层；失败、拒绝与重试继续正常。旧测试中的加载浮层预期改为本轮确认的静默加载预期。

## frontend--field-calendar

### Requirement: 月视图在加载与失败时保持整月平铺

#### Scenario: 加载中的网格
- Test/check:
  - [X] flutter test test/field/calendar
- Assertion scope: 请求未返回与返回后保持七列整月几何，无加载浮层；失败保留说明与重试。
- Coverage note: 原套件已有网格、快照与失败输入；加载文案预期按本轮决策更新。

#### Scenario: 失败时的网格
- Test/check:
  - [X] flutter test test/field/calendar
- Assertion scope: 请求未返回与返回后保持七列整月几何，无加载浮层；失败保留说明与重试。
- Coverage note: 原套件已有网格、快照与失败输入；加载文案预期按本轮决策更新。

#### Scenario: 数据到达后不变形
- Test/check:
  - [X] flutter test test/field/calendar
- Assertion scope: 请求未返回与返回后保持七列整月几何，无加载浮层；失败保留说明与重试。
- Coverage note: 原套件已有网格、快照与失败输入；加载文案预期按本轮决策更新。

## frontend--field-daily-plans

### Requirement: 加载、失败与刷新

#### Scenario: 首次加载不闪整页
- Test/check:
  - [X] flutter test test/field/home/home_loading_snapshot_test.dart test/field/daily_plans
- Assertion scope: 首次读取及刷新无加载浮层、完整快照和+n保持；失败重试、领域文案及在途写入协调按原断言保留。
- Coverage note: 原套件已有网格、快照与失败输入；加载文案预期按本轮决策更新。

#### Scenario: 刷新失败保留旧内容
- Test/check:
  - [X] flutter test test/field/home/home_loading_snapshot_test.dart test/field/daily_plans
- Assertion scope: 首次读取及刷新无加载浮层、完整快照和+n保持；失败重试、领域文案及在途写入协调按原断言保留。
- Coverage note: 原套件已有网格、快照与失败输入；加载文案预期按本轮决策更新。

#### Scenario: 刷新中保留旧快照
- Test/check:
  - [X] flutter test test/field/home/home_loading_snapshot_test.dart test/field/daily_plans
- Assertion scope: 首次读取及刷新无加载浮层、完整快照和+n保持；失败重试、领域文案及在途写入协调按原断言保留。
- Coverage note: 原套件已有网格、快照与失败输入；加载文案预期按本轮决策更新。

#### Scenario: 同账号刷新不取消在途PATCH
- Test/check:
  - [X] flutter test test/field/home/home_loading_snapshot_test.dart test/field/daily_plans
- Assertion scope: 首次读取及刷新无加载浮层、完整快照和+n保持；失败重试、领域文案及在途写入协调按原断言保留。
- Coverage note: 原套件已有网格、快照与失败输入；加载文案预期按本轮决策更新。

#### Scenario: 同账号刷新不取消在途POST
- Test/check:
  - [X] flutter test test/field/home/home_loading_snapshot_test.dart test/field/daily_plans
- Assertion scope: 首次读取及刷新无加载浮层、完整快照和+n保持；失败重试、领域文案及在途写入协调按原断言保留。
- Coverage note: 原套件已有网格、快照与失败输入；加载文案预期按本轮决策更新。

#### Scenario: 同账号刷新不取消在途DELETE
- Test/check:
  - [X] flutter test test/field/home/home_loading_snapshot_test.dart test/field/daily_plans
- Assertion scope: 首次读取及刷新无加载浮层、完整快照和+n保持；失败重试、领域文案及在途写入协调按原断言保留。
- Coverage note: 原套件已有网格、快照与失败输入；加载文案预期按本轮决策更新。

#### Scenario: 状态文案使用每日事项
- Test/check:
  - [X] flutter test test/field/home/home_loading_snapshot_test.dart test/field/daily_plans
- Assertion scope: 首次读取及刷新无加载浮层、完整快照和+n保持；失败重试、领域文案及在途写入协调按原断言保留。
- Coverage note: 原套件已有网格、快照与失败输入；加载文案预期按本轮决策更新。

#### Scenario: 空态、断网与无权限可区分
- Test/check:
  - [X] flutter test test/field/home/home_loading_snapshot_test.dart test/field/daily_plans
- Assertion scope: 首次读取及刷新无加载浮层、完整快照和+n保持；失败重试、领域文案及在途写入协调按原断言保留。
- Coverage note: 原套件已有网格、快照与失败输入；加载文案预期按本轮决策更新。

#### Scenario: 坏数据不覆盖完整快照
- Test/check:
  - [X] flutter test test/field/home/home_loading_snapshot_test.dart test/field/daily_plans
- Assertion scope: 首次读取及刷新无加载浮层、完整快照和+n保持；失败重试、领域文案及在途写入协调按原断言保留。
- Coverage note: 原套件已有网格、快照与失败输入；加载文案预期按本轮决策更新。

## frontend--field-calendar

### Requirement: 翻页加载状态、快速连续与中断收束

#### Scenario: 加载或失败状态随页运动
- Test/check:
  - [X] flutter test test/field/calendar
- Assertion scope: 月周读取无加载浮层、失败仍对应日期；原日视图状态、连续翻阅、中断收束与短滑/点击/刷新断言保持。
- Coverage note: 只修改周/月加载浮层预期，日视图的页内加载不删除。

#### Scenario: 快速连续与中途离开
- Test/check:
  - [X] flutter test test/field/calendar
- Assertion scope: 月周读取无加载浮层、失败仍对应日期；原日视图状态、连续翻阅、中断收束与短滑/点击/刷新断言保持。
- Coverage note: 只修改周/月加载浮层预期，日视图的页内加载不删除。

#### Scenario: 各方向短滑与轻触不误翻
- Test/check:
  - [X] flutter test test/field/calendar
- Assertion scope: 月周读取无加载浮层、失败仍对应日期；原日视图状态、连续翻阅、中断收束与短滑/点击/刷新断言保持。
- Coverage note: 只修改周/月加载浮层预期，日视图的页内加载不删除。

#### Scenario: 标题手势达到阈值仍翻页
- Test/check:
  - [X] flutter test test/field/calendar
- Assertion scope: 月周读取无加载浮层、失败仍对应日期；原日视图状态、连续翻阅、中断收束与短滑/点击/刷新断言保持。
- Coverage note: 只修改周/月加载浮层预期，日视图的页内加载不删除。
