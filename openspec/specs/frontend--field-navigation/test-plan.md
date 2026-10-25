# frontend--field-navigation Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 员工端底部导航

#### Scenario: 导航入口构成

- Test/check:
  - [X] pandora_actions/test/field/navigation/field_tabs_test.dart::五个入口在界面上都可点，且各自呈现自己的栏
- Assertion scope: 底部导航有五个入口，逐个点击呈现各自栏。

### Requirement: 无导航不可达的顶层页面

#### Scenario: 遍历顶层页面

- Test/check:
  - [X] pandora_actions/test/field/navigation/field_tabs_test.dart::遍历全部顶层页面，每个都能由某个入口到达
- Assertion scope: 遍历全部员工端顶层页面，每页都能由底部导航入口到达。

### Requirement: 日志入口的两个面与入口方向

#### Scenario: 从视图页眉进入十大任务面

- Test/check:
  - [X] pandora_actions/test/field/navigation/field_journal_flip_test.dart::入口在视图页眉：从视图进入落在十大任务面，且不换路由
  - [X] pandora_actions/test/field/navigation/field_shell_integration_test.dart::从视图页眉进入另一面：切栏改面，不换路由销毁宿主
- Assertion scope: 视图页眉入口切到日志栏并呈现十大任务面，不替换日志面根路由或销毁两面宿主。

#### Scenario: 日志页眉不含任务入口

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::日志正式入口唯一人员查找打开PeopleLookupPage，返回保留月份；退出/换账号关闭，不调用旧下级
- Assertion scope: 日志月历页眉只有创建日志和唯一“人员查找”动作；没有“切换到个人十大任务”或旧“查看下级日志”快捷动作。
- Coverage note: 本用例只实际覆盖 logout，不单独覆盖 A→B 换账号。

#### Scenario: 从十大任务面回到日志

- Test/check:
  - [X] pandora_actions/test/field/navigation/field_journal_flip_test.dart::从十大任务面回到日志：只改面不换路由，两面宿主都保活
  - [X] pandora_actions/test/field/navigation/field_journal_face_header_test.dart::返回日志只改面，另一面在进入前不构建、进入后保活
- Assertion scope: 回落动作只改面、不换路由；十大任务面仍 mounted，日志面草稿/状态保留。

#### Scenario: 动作有文字说明

- Test/check:
  - [X] pandora_actions/test/field/navigation/field_journal_flip_test.dart::翻转控件有文字说明，指出切换后到达的面，且两面文案不同
- Assertion scope: 动作带 tooltip/语义说明，指出切换后到达日志面；两面文案不同。

### Requirement: 日志双面入口保持既有业务范围

#### Scenario: 不恢复全任务列表

- Test/check:
  - [X] pandora_actions/test/field/navigation/field_journal_flip_test.dart::日志入口的两个面不出现全任务列表、全任务过滤或创建入口
- Assertion scope: 日志入口两个面不出现全任务列表、全任务过滤或任务创建入口。

#### Scenario: 选择子流程不是全任务浏览

- Test/check:
  - [X] pandora_actions/test/field/navigation/field_journal_flip_test.dart::日志入口的两个面不出现全任务列表、全任务过滤或创建入口
- Assertion scope: 同一测试确认两面不扩展到全任务浏览；独立选择列表的“只返回本人名单勾选”未在本测试内单独断言。

### Requirement: 未选中页不产生常驻加载态与无效请求

#### Scenario: 未选中页没有常驻加载动画

- Test/check:
  - [X] pandora_actions/test/field/navigation/field_shell_visibility_test.dart::未选中页不呈现加载动画
- Assertion scope: 不可见栏不呈现常驻加载动画。

#### Scenario: 未选中页不发无效请求

- Test/check:
  - [X] pandora_actions/test/field/navigation/field_shell_visibility_test.dart::未选中页不发无效请求，切回后只加载一次
- Assertion scope: 不可见栏不发只有在可见时才需要的请求；切回只加载一次。

#### Scenario: 切回只加载一次

- Test/check:
  - [X] pandora_actions/test/field/navigation/field_shell_visibility_test.dart::未选中页不发无效请求，切回后只加载一次
- Assertion scope: 切回目标栏最多发起一次有意义的加载，不叠加重复请求。

#### Scenario: 加载随可见性结束

- Test/check:
  - [X] pandora_actions/test/field/navigation/field_shell_visibility_test.dart::加载过程中离开可见范围：不再呈现进行中，切回按当前数据决定
- Assertion scope: 加载中离开可见范围后不再呈现进行中；切回按当前数据决定是否加载。
