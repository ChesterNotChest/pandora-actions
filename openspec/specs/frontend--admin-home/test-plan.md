# frontend--admin-home Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 管理端有首页并展示统计信息

#### Scenario: 登录后进入首页

- Test/check:
  - [X] pandora_actions/test/admin/home/admin_home_page_test.dart::五项都在，全部如实报暂不可用，不显示 0、不显示任务统计
  - [X] pandora_actions/test/admin/home/admin_home_models_test.dart::恰好是规格规定的五项，且不含任务统计或效率指标
  - [X] pandora_actions/test/admin/shell/admin_page_dependencies_wiring_test.dart::生产页面绑定从 AdminPageDependenciesScope 取得真实端口
  - [X] pandora_actions/test/admin/ui_audit/web_ui_audit_render_test.dart::首页 $viewportName $scaleName：保存生产渲染并记录指标卡几何
- Assertion scope: 页面渲染五个指标标签各一次且顺序固定；AdminApp 以初始路由 `/` 启动并显示注入端口读数；真实外壳下存在 4 张指标卡与 1 张绿墙卡。
- Coverage note: 「登录成功后跳转到首页」没有本规格内的断言，由 `frontend--admin-shell` 的准入用例间接覆盖。

#### Scenario: 不展示任务统计

- Test/check:
  - [X] pandora_actions/test/admin/home/admin_home_page_test.dart::五项都在，全部如实报暂不可用，不显示 0、不显示任务统计
  - [X] pandora_actions/test/admin/home/admin_home_page_test.dart::显示五项真实数值，真实零显示 0
  - [X] pandora_actions/test/admin/home/admin_home_models_test.dart::恰好是规格规定的五项，且不含任务统计或效率指标
- Assertion scope: 首页全部文本不含「任务/效率/完成率/进行中/已关闭」，指标拼接名不含任务类字眼，计数指标恰为 4 项且不含绿墙。

### Requirement: 首页各指标取自各自实体的真实计数

#### Scenario: 离职者不计入在岗人数

- Test/check:
  - [ ] 覆盖缺口：无用例构造 `DISABLED` 用户并断言其不计入在岗人数；前端只断言卡面不出现 `DISABLED` 字样，计数层无证据。
- Assertion scope: 无。

#### Scenario: 空集合显示零

- Test/check:
  - [X] pandora_actions/test/admin/home/admin_home_page_test.dart::显示五项真实数值，真实零显示 0
  - [X] pandora_actions/test/admin/home/admin_home_controller_test.dart::五项各自读取一次，真实零显示 0 而不是暂不可用
  - [X] pandora_actions/test/admin/home/admin_home_models_test.dart::ready 才有数值，真实零也是 ready
  - [X] pandora_actions/test/api_admin/home/backend_admin_home_repository_test.dart::缺少计数字段时显式失败，不返回 0
- Assertion scope: 真实零渲染为 `0` 且五项都是 ready；缺字段的响应抛 `BackendUnavailable` 而不是补 0，两侧边界都覆盖。

#### Scenario: 已归档目标仍计入目标数

- Test/check:
  - [X] pandora_actions/test/admin/home/admin_home_controller_test.dart::目标数按来源读数原样呈现，不做客户端加减
  - [ ] 覆盖缺口：没有「目标归档前后目标数不变」的用例；归档计入属来源表口径，前端只证明原样透传。
- Assertion scope: 目标数按来源读数原样呈现并随刷新更新，客户端不做加减或过滤。

### Requirement: 绿墙按业务日期聚合真实日志量

#### Scenario: 当天重写不重复计数

- Test/check:
  - [X] pandora_actions/test/admin/home/journal_wall_test.dart::同一业务日期只出现一次（同一人同日改写不重复计数）
  - [X] pandora_actions/test/admin/home/admin_home_controller_test.dart::同一业务日期出现多个值按不可信处理：不求和、不重复计数
  - [ ] 覆盖缺口：后端「一人一日一值」的聚合实现无测试；前端只验证不累加、重复读数判为不可信。
- Assertion scope: 同一业务日期只保留一个读数；重复读数按不可信失败处理，不求和抬高当日量。

#### Scenario: 不暴露个人明细

- Test/check:
  - [X] pandora_actions/test/admin/home/admin_home_page_test.dart::按天呈现每天保存的日志数，格提示只有日期与条数
  - [X] pandora_actions/test/admin/home/admin_home_models_test.dart::每日读数只有业务日期与条数，相等性按两者判定
- Assertion scope: 32 个格提示全部匹配「日期 · N 条」，不含作者与原文；模型只有日期与条数两个字段。

#### Scenario: 格的深浅只反映真实量

- Test/check:
  - [X] pandora_actions/test/admin/home/journal_wall_test.dart::两个不同条数一定得到不同深浅
  - [X] pandora_actions/test/admin/home/journal_wall_test.dart::0 条为空白格；只有真实条数决定深浅且严格单调
  - [X] pandora_actions/test/admin/home/admin_home_controller_test.dart::按日条数换算成展示数据：最大值为最深，深浅随条数单调
  - [X] pandora_actions/test/admin/home/admin_home_page_test.dart::浅深主题下格的深浅都取自当前主题角色
- Assertion scope: 标尺对 1..max 严格递增并落在 (0,1]；0 条为空白格；深浅取自主题角色（浅/深主题色不同），无硬编码色阶与等级名。

### Requirement: 首页统计跨模块聚合且不建立统计表

#### Scenario: 计数责任留在来源表

- Test/check:
  - [X] pandora_actions/test/api_admin/home/backend_admin_home_repository_test.dart::五项指标读取真实端点、Bearer 头与参数
  - [ ] 覆盖缺口：无「不存在另建统计表/汇总实体/缓存快照」的结构性检查；前端只证明五项各打各自来源端点、没有单一聚合端点。
- Assertion scope: 五项分别请求 `/api/users/active-count`、`/api/departments/count`、`/api/teams/count`、`/api/goals/count`、`/api/journals/green-wall`，均带 Bearer，绿墙只带 start/end。

#### Scenario: 单项来源失败

- Test/check:
  - [X] pandora_actions/test/admin/home/admin_home_page_test.dart::单项来源失败只影响该项，其余照常显示真实数值
  - [X] pandora_actions/test/admin/home/admin_home_controller_test.dart::团队数失败时只有该项暂不可用，其余照常显示真实数据
  - [X] pandora_actions/test/admin/home/admin_home_page_test.dart::绿墙无权限只影响绿墙，其余指标照常
  - [X] pandora_actions/test/api_admin/home/backend_admin_home_repository_test.dart::权限拒绝映射为 MetricDenied，服务端失败映射为 BackendUnavailable
- Assertion scope: 失败项显示「暂不可用」而不冒零，其余项保持真实值；绿墙被拒只影响绿墙。

### Requirement: 绿墙及范围展示尺寸

#### Scenario: 绿墙与范围在卡内展示

- Test/check:
  - [X] pandora_actions/test/admin/home/admin_home_page_test.dart::桌面首页绿墙填充剩余空间且页面不纵向滚动
  - [X] pandora_actions/test/admin/home/admin_home_page_test.dart::窄屏放大字号仍可读且不溢出
- Assertion scope: 桌面内容不溢出且卡片占据剩余空间，窄屏放大字号仍可读；具体视觉位置和字号由本机页面审核补足。
- Coverage note: 网格及统计范围相对蓝框的视觉效果等待用户确认。

### Requirement: 首页绿墙内容填充卡片

#### Scenario: 宽屏绿墙随卡片放大

- Test/check:
  - [X] pandora_actions/test/admin/home/admin_home_page_test.dart::桌面首页绿墙填充剩余空间且页面不纵向滚动
  - [X] pandora_actions/test/admin/home/admin_home_page_test.dart::窄屏放大字号仍可读且不溢出
  - [X] pandora_actions/test/admin/home/admin_home_page_test.dart::点击「重新读取指标」重读五项，刷新中保留旧值
- Assertion scope: 桌面固定高度、窄屏和放大字号不溢出，刷新旧数据可用且无布局异常。
- Coverage note: 卡内填充、放大尺寸及留白由本机截图和用户审核确认；变更计划引用的 `home_refresh_intrinsic_test.dart` 当前不存在，刷新旧值由 `admin_home_page_test.dart` 对应用例覆盖。

## 缺口汇总

- `离职者不计入在岗人数`：缺 `DISABLED` 用户参与计数的断言（计数层）。
- `已归档目标仍计入目标数`：缺归档前后计数不变用例。
- `当天重写不重复计数`：缺后端一人一日一值聚合的测试。
- `计数责任留在来源表`：缺「无统计表/汇总实体」的结构性检查。
- `登录后进入首页`：缺登录成功→首页的路由级断言（由 shell 准入用例间接覆盖）。


### Requirement: 首页全量紧凑且不全局缩放

#### Scenario: 首页全量缩小与标题字号上限

- Test/check:
  - [ ] pandora_actions/test/admin/home/admin_home_page_test.dart::首页全量缩小且字号不超过本页标题
  - [ ] pandora_actions/test/admin/home/admin_home_page_test.dart::指标与绿墙AsyncRegion最小高度收紧
- Assertion scope: 拟建断言指标数字字号不超过 32，首页标题保持本页实际 36，卡片/绿墙其他文字不超过 36；卡片内边距、间距、绿墙日格与图例小于旧布局，五项真实数据仍显示；指标 `AsyncRegion.minHeight=32`、绿墙 128 或内容自然高，ready 态无额外空白，加载/失败/重试仍显示。

#### Scenario: 不无条件放大且全局不缩放

- Test/check:
  - [ ] pandora_actions/test/admin/home/admin_home_page_test.dart::首页无纵向填充和FittedBox但保留横向Expanded
  - [ ] pandora_actions/test/admin/home/admin_home_page_test.dart::宽屏卡片仍按行等宽且不纵向撑满
- Assertion scope: 拟建断言标题行 `Expanded`、指标卡横向 `Expanded` 等宽布局保留；只不存在 `fillHeight` 的纵向 `Expanded`、绿墙 `FittedBox`/整页 `Transform`；宽屏额外空间不把卡片/绿墙纵向撑满，页面正常滚动，操作可达。

#### Scenario: 紧凑控件不压内容容器

- Test/check:
  - [ ] pandora_actions/test/admin/home/admin_home_page_test.dart::首页操作控件28且指标卡绿墙不压扁
- Assertion scope: 拟建断言首页“重新读取指标”等操作控件视觉高度不超过 28、命中不缩小；指标卡、绿墙格、图例和文字不被同步压扁或裁切，大字可增高。


### Requirement: 绿墙使用连续八个月窗口且保留范围校验

#### Scenario: 八个月窗口起止

- Test/check:
  - [ ] pandora_actions/test/admin/home/admin_home_controller_test.dart::八个月窗口从当前月前7月1日到今天
  - [ ] pandora_actions/test/admin/home/admin_home_controller_test.dart::八个月窗口跨年正确
- Assertion scope: 拟建断言今天是 2026-09-01 时窗口为 2026-02-01 至 2026-09-01（213 天），不是 84 天；跨年按当前月前 7 个月 1 日计算，截至业务今天。

#### Scenario: 不造未来日期或计数

- Test/check:
  - [ ] pandora_actions/test/admin/home/journal_wall_test.dart::八个月按周对齐且未来只作非数据占位
- Assertion scope: 拟建断言按周对齐多出的未来日期 `isData=false`、不显示计数、不计入最大量/空窗口；最后真实数据日为今天。

#### Scenario: 八个月请求仍保留范围校验

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/JournalTest/JournalReaderBoundaryTest.java::八个月窗口合法且逆序拒绝
  - [ ] pandora_actions/test/admin/home/admin_home_page_test.dart::八个月请求仍带起止并保留覆盖校验
- Assertion scope: 拟建断言 8 个自然月 from/to 被接受，start>end 仍 400；适配器/页面继续拒绝越界、重复、负数、无交集/覆盖不足按实际交集呈现；不因删除卡面范围面板删除请求或数据校验。

#### Scenario: 卡面无统计范围但数据完整

- Test/check:
  - [ ] pandora_actions/test/admin/home/admin_home_page_test.dart::卡面只有说明网格图例且数据完整
- Assertion scope: 拟建断言卡面不出现“统计范围”、日期范围块或“最近X周”，但读图说明、网格、图例、空窗口提示与真实日期格完整；请求窗口仍覆盖 8 个月。
