# Tasks

## 1. 工龄和手机号

- [x] 1.1 实现 backend--user「用户详情提供真实日历工龄」的日历年月日与只读实时派生，运行 EmploymentDurationTest 的 calendarDuration/detailContract。
- [x] 1.2 实现 frontend--field-profile「陈列个人信息」「本人资料字段校验边界」的全部场景，补齐 profile_personal_preferences_test.dart 与旧测试适配并运行相关资料测试。

## 2. 个人置顶

- [x] 2.1 实现 backend--task「当前用户独立任务置顶」隔离、幂等与授权校验，新增迁移；通过 TaskPinTest 对应场景。
- [x] 2.2 实现 backend--task「显式个人排序先于分页」及原排序要求的兼容路径，通过 filteredPagination/otherViewsUnchanged 与原任务查询测试。
- [x] 2.3 从服务端导出 OpenAPI 并重新生成客户端，通过契约与静态检查。
- [x] 2.4 实现 frontend--field-task-overview「任务列表提供个人置顶」，通过 pin save reload failure / pin stale context 两主题测试。

## 3. 筛选提示与展示

- [x] 3.1 按用户明确选择恢复透明底、独立占位且可点击箭头，通过 filter overflow hint 窄屏、几何隔离、点击滚动、宽屏和resize测试。
- [x] 3.2 实际 Flutter 页面截图展示工龄、电话、任务置顶和横向筛选箭头，等待用户截图审阅。保留MySQL迁移和未覆盖组合的真实缺口。

## Workflow follow-up

- 截图审核前不提交；本轮不推送、不归档，不修改其他活动变更。


## 2026-11-18 实施记录

后端定向129项通过；前端相关集首次197项通过、1项旧请求形状断言失败，该API文件9项修正补跑全通过。最后筛选箭头/置顶/双主题截图5项通过，旧主题代表页基线检查通过。Flutter analyze无问题，724文件格式检查0改动，git diff --check及本change strict校验通过。新工龄字段、置顶接口及personalOrder从独立MySQL测试库实际服务导出，V48迁移/实体校验与客户端重新生成成功；未使用已有开发库。执行日志在outputs/personal-pins-*.log。

置顶SQL分页/过滤/用户隔离验证使用SQLite；MySQL实际排序与并发、Android真机和完整视觉组合仍未验收，不以迁移启动成功替代它们。test-plan勾选代表映射确认，当前映射未统一复核勾选，不代表上述测试未运行。既有eventType检查缺口保留。

截图来自实际Flutter页面、样例仓储数据，浅色办公/卡通两套共6张，位置outputs/style-review/personal-changes/。3.2等待用户截图审阅，不提交、不推送、不归档。官方openspec-verify-change技能当前未安装，未伪造verify产物或独立实现审阅结论；现有测试和逐项核对不等同该官方流程。

2026-11-18 截图反馈：筛选右箭头去掉表面色块，使用透明Material及透明按钮底色；不改提示显隐、点击范围与滚动。重新生成浅色卡通任务列表截图，待用户审阅。

2026-11-18 再次截图反馈：取消Stack叠放，改为Row中的独立箭头区和ClipRect滚动区，间隔8dp，显式垂直居中；新增几何断言确认内容区与箭头不重叠且中心纵坐标一致。相关交互与截图5项通过。截图outputs/style-review/personal-changes/tasks-arrow-aligned.png，待审阅。

2026-11-18 最新反馈覆盖此前点击式箭头：滚动视口恢复与搜索栏同宽，箭头14dp浮在右侧既有留白、透明底且IgnorePointer/ExcludeSemantics，无按钮或焦点。独立计划审阅通过；同宽、居中、非交互、横滑及宽屏/resize检查通过，截图已重新生成：outputs/style-review/personal-changes/tasks-passive-arrow.png。此前独立占位或点击滚动描述为历史记录，不再是现行行为。

2026-11-18 用户明确选择恢复透明底、独立占位箭头，覆盖此前被动浮动方案。已恢复Row/ClipRect隔离、8dp间距、垂直居中和点击向右滚动；计划独立复核通过。相关交互/截图5项通过。最新截图outputs/style-review/personal-changes/tasks-restored-arrow.png，待审阅；不提交或推送。

## 2026-11-18 发布授权

用户在审阅并选定透明底、独立占位箭头版本后，明确授权推送至新分支feat-limit-phonenum并创建合入dev的PR，要求说明卡通主题及本轮修改。本次授权覆盖此前不提交、不推送的阶段描述；保留此前暂不归档选择，活动规格、实机/MySQL排序并发及组合验收缺口如实保留。无关本地修改不随提交。

## 4. PR76 审查修复

- [x] 4.1 修复置顶写入与筛选读取的代数混用，同账号按当前条件刷新及失败反馈，保留账号隔离；更新 pin stale context 回归覆盖并运行定向检查。

PR76审查修复：同账号写入成功取消待触发搜索计时器，按当前条件刷新；失败提示不受查询代数变化影响；repository隔离与旧读取代数保护保留。定向Flutter测试28项通过，flutter analyze无问题，Dart相关文件格式检查0改动，本change严格校验通过。未运行后端或全量测试，未等待远程CI；既有验收缺口保留。

## 5. 员工信息业务规则与 A 用例补足

- [x] 5.1 统一姓名、身份证、推导生日及大陆手机号的服务端写入校验，保留身份权限、唯一约束和历史非身份资料维护。
- [x] 5.2 在既有测试中补齐姓名五点、身份证日期与校验位、生日独立写入拒绝和同步推导、三个入口手机号等价类。
- [x] 5.3 复用人员表单预适配，统一手机号边界并验证实际序列化不包含生日字段；生成实际页面截图。
- [x] 5.4 导出实际 OpenAPI 并重新生成客户端，校正 A 报告及 Scenario 映射，运行相关检查后提交推送。

员工字段验证：后端定向批次 133 项通过，最终用户请求/控制器/服务 90 项通过；本人手机号 trim 补例单方法通过。实际隔离库 OpenAPI 导出、客户端生成及 Flutter analyze 通过。人员与个人资料前端 258 项通过，仓储新合同复验 11 项通过；截图已生成并经用户确认通过。

受新姓名规则影响的审计脱敏与登录名大小写 MySQL 夹具已改为合法姓名，隔离 MySQL 8.4 下 5 项通过（.cache/pr80-mysql-fixtures.log）。
