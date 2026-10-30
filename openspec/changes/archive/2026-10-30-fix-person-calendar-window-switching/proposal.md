# Proposal

## Why

人员详情在翻月、翻周、翻日或切换月/周/日视图时，会先把整页状态改成加载并清空概览，导致已授权资料卡、日历卡和页面滚动位置整体消失再出现，形成整页跳闪。加载期间也没有明确隔离当前日期窗口，用户容易把旧月份的完成率、日志或任务误认为新月份数据。同时，日历区域只能点按钮翻页，缺少符合移动端习惯的左右滑动翻阅。

## What Changes

- 同一人员、已获得授权的窗口切换不再替换整页：保留身份/联系方式资料卡、固定 396 高日历卡和页面滚动位置，只在完成率、日历任务区、日志列表等数据区域表达加载。
- 当前窗口的任务、日志 marker、当月日志列表和完成率仅在当前人员、当前日期窗口的三源读取完成后渲染；切换期间旧窗口的数据不进入新日期区域。
- 暂时加载、刷新失败、窗口切换失败、401/403 和会话/目标变化保持不同边界：加载不清空；当前窗口切换读取失败按既有规格整页清空并显示失败；401/403、认证失效和目标变化直接清空已授权资料。
- 读取继续使用窗口 generation 隔离，旧窗口迟到的任务、日志、概览响应不能覆盖新窗口。
- 人员详情日历区域支持左右滑动：月视图翻上一/下一月，周视图翻上一/下一周，日视图翻上一/下一天；保留现有按钮、月/周纵向滚动、任务点击与日期操作，通过手势方向判定避免误触冲突。
- 增加对应 widget 测试、加载中真实截图与测试映射；不改变本人主日历、底部导航、后端接口或权限矩阵。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

- `frontend--field-person-calendar`: 窗口切换期间稳定页面外壳、局部加载、旧日期数据隔离、失败/权限清理边界，以及按当前视图粒度左右滑动翻页。

## Impact

- `pandora_actions/lib/field/features/person_calendar/field_person_calendar_page.dart`
- `pandora_actions/test/field/person_calendar/` 下新增与既有人员详情测试、截图测试
- `openspec/changes/fix-person-calendar-window-switching/`
- 不修改 `calendar_controller.dart` 的本人日历路径，不修改后端、OpenAPI、权限矩阵、其他任务或已归档规格；不 commit、不 push。
