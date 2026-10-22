# frontend--design-language 测试覆盖

规格：[spec.md](spec.md)

本台账为本轮增量：只记录本 change 涉及或改变的 Requirement/Scenario；未涉及的既有映射未逐条重审。新增/变化行已复核实际断言与本轮运行结果。

## 当前场景映射

| Requirement | Scenario | 覆盖状态 | 测试位置与 nodeid/参数 | 验证范围或缺口 |
|---|---|---|---|---|
| 下拉刷新与内容拖动具有明确边界 | 排序拖动与刷新互不触发 | 已覆盖 | [pull_to_refresh_test.dart](../../../pandora_actions/test/core/ui/pull_to_refresh_test.dart)::从把手开始的拖动只重排，不触发刷新 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 下拉刷新与内容拖动具有明确边界 | 普通浏览不刷新 | 已覆盖 | [pull_to_refresh_test.dart](../../../pandora_actions/test/core/ui/pull_to_refresh_test.dart)::主内容未回到起点时下拉只改变滚动位置 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 下拉刷新与内容拖动具有明确边界 | 内层内容滚动不刷新页面 | 已覆盖 | [pull_to_refresh_test.dart](../../../pandora_actions/test/core/ui/pull_to_refresh_test.dart)::顶部/中段/末尾从区内拖动：只滚区内容，不刷新也不拖动页面 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 下拉刷新与内容拖动具有明确边界 | 空白与短内容仍可下拉刷新 | 已覆盖 | [pull_to_refresh_test.dart](../../../pandora_actions/test/core/ui/pull_to_refresh_test.dart)::内容不足一屏时下拉仍可触发刷新 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 下拉刷新与内容拖动具有明确边界 | 日历文字拖动不改变任务 | 已覆盖 | [calendar_text_gesture_test.dart](../../../pandora_actions/test/field/calendar/calendar_text_gesture_test.dart)::calendarText_dragStaysStatic_andUsesPageThreshold | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 下拉刷新与内容拖动具有明确边界 | 日历时间网格纵向滚动不翻周 | 已覆盖 | [calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekGrid_verticalScrollDoesNotChangeWeek | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 放不下的单行文本自动滚动并可手动拖动查看 | 任务名超出格子宽度 | 已覆盖 | [overflow_text_test.dart](../../../pandora_actions/test/core/ui/overflow_text_test.dart)::宽度超出：保持单行、可滚动、并给出贴边提示 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 放不下的单行文本自动滚动并可手动拖动查看 | 日历长名称不自动滚动 | 已覆盖 | [calendar_text_gesture_test.dart](../../../pandora_actions/test/field/calendar/calendar_text_gesture_test.dart)::calendarText_weekBlockWrapsWithoutAutoScroll | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 放不下的单行文本自动滚动并可手动拖动查看 | 任务条上的名字完整可读 | 已覆盖 | [calendar_text_gesture_test.dart](../../../pandora_actions/test/field/calendar/calendar_text_gesture_test.dart)::calendarText_weekBlockWrapsWithoutAutoScroll | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 放不下的单行文本自动滚动并可手动拖动查看 | 拖动后内容完整可读 | 已覆盖 | [overflow_text_test.dart](../../../pandora_actions/test/core/ui/overflow_text_test.dart)::自动滚动到末尾后停顿并回卷，末尾没有任何字符被永久遮住 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 放不下的单行文本自动滚动并可手动拖动查看 | 未超出时不出现拖动提示 | 已覆盖 | [overflow_text_test.dart](../../../pandora_actions/test/core/ui/overflow_text_test.dart)::宽度未超出：不滚动，也不出现任何「还能拖」的提示 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 放不下的单行文本自动滚动并可手动拖动查看 | 按住时暂停并接管 | 已覆盖 | [overflow_text_test.dart](../../../pandora_actions/test/core/ui/overflow_text_test.dart)::手指按住：自动滚动暂停并由该次拖动接管，抬手后恢复 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 堆叠超出的内容可纵向拖动查看 | 某一周任务纵向排列超出 | 已覆盖 | [calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekGrid_scrollsToAllTasksWithoutStackedOverlap | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 堆叠超出的内容可纵向拖动查看 | 主页板块条目超出 | 已覆盖 | [overflow_blocks_test.dart](../../../pandora_actions/test/core/ui/overflow_blocks_test.dart)::超出容器高度时可以上下来回拖动，拖到底能看到全部条目 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 堆叠超出的内容可纵向拖动查看 | 提示按需出现 | 已覆盖 | [overflow_blocks_test.dart](../../../pandora_actions/test/core/ui/overflow_blocks_test.dart)::提示按需出现：到一端后该侧提示撤销 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 堆叠超出的内容可纵向拖动查看 | 无溢出时不强制可滑动 | 已覆盖 | [overflow_blocks_test.dart](../../../pandora_actions/test/core/ui/overflow_blocks_test.dart)::无溢出时不强制可滑动，也不出现拖动提示 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 堆叠超出的内容可纵向拖动查看 | 月格摘要例外 | 已覆盖 | [field_calendar_page_test.dart](../../../pandora_actions/test/field/calendar/field_calendar_page_test.dart)::五条任务显示前三条与省略号提示，且不写 +n 计数 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 两个拖动方向各有所指 | 两种情形同时出现 | 已覆盖 | [overflow_text_test.dart](../../../pandora_actions/test/core/ui/overflow_text_test.dart)::拖动只移动文字自身：容器尺寸与条目宽度位置不变<br>[overflow_blocks_test.dart](../../../pandora_actions/test/core/ui/overflow_blocks_test.dart)::超出容器高度时可以上下来回拖动 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 两个拖动方向各有所指 | 斜向手势只触发一边 | 已覆盖 | [pull_to_refresh_test.dart](../../../pandora_actions/test/core/ui/pull_to_refresh_test.dart)::横向占优的手势不触发刷新 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 两个拖动方向各有所指 | 轻点仍算点击 | 已覆盖 | [overflow_text_test.dart](../../../pandora_actions/test/core/ui/overflow_text_test.dart)::轻点仍算点击：位移未超过阈值时不被拖动吞掉 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 两个拖动方向各有所指 | 日历不争夺横向文字拖动 | 已覆盖 | [calendar_text_gesture_test.dart](../../../pandora_actions/test/field/calendar/calendar_text_gesture_test.dart)::calendarText_doesNotConsumePageHorizontalSwipe | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 拖动手势在各处一致 | 两处手势一致 | 已覆盖 | [overflow_text_test.dart](../../../pandora_actions/test/core/ui/overflow_text_test.dart)::拖动只移动文字自身：容器尺寸与条目宽度位置不变<br>[overflow_blocks_test.dart](../../../pandora_actions/test/core/ui/overflow_blocks_test.dart)::拖到底能看到全部条目 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 拖动手势在各处一致 | 不同情形不强行同款提示 | 已覆盖 | [overflow_text_test.dart](../../../pandora_actions/test/core/ui/overflow_text_test.dart)::宽度未超出：不滚动，也不出现任何「还能拖」的提示<br>[overflow_blocks_test.dart](../../../pandora_actions/test/core/ui/overflow_blocks_test.dart)::无溢出时不强制可滑动 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 拖动手势在各处一致 | 日历不获得拖动提示 | 已覆盖 | [calendar_text_gesture_test.dart](../../../pandora_actions/test/field/calendar/calendar_text_gesture_test.dart)::calendarText_noAutoScrollOrDragHint | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 任务的着色统一为低饱和半透明 | 任务条不再整片实心 | 已覆盖 | [calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekBlock_usesLowSaturationTint | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 任务的着色统一为低饱和半透明 | 同一状态各处一致 | 已覆盖 | [calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::taskTint_consistentAcrossCalendarViews<br>[field_calendar_page_test.dart](../../../pandora_actions/test/field/calendar/field_calendar_page_test.dart)::任务块使用低饱和半透明底色与细边界，不是高饱和实心块 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 任务的着色统一为低饱和半透明 | 叠加处仍可分辨 | 已覆盖 | [calendar_week_time_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart)::weekOverlapBlocks_keepVisibleBoundaries | 已复核断言并运行；本轮结果与边界见下方验证记录。 |

## 最近验证

- 时间：2026-10-22 +08:00；交付实现 `68d4f35`、`a07569b`、`88319b2`、`eb930f2`。
- 主 spec SHA256：`fc0a7e15a7141b44527ed7035ca57cb7e18c237427c5a3cc3273a9ae3773a841`。
- 前端：`flutter test --no-pub --reporter expanded` → 2316 通过、0 失败、0 跳过；进程内清空 HTTP(S) 代理，`NO_PROXY=localhost,127.0.0.1,::1`。
- 后端对应认证/权限：`mvnw.cmd -q -Dtest=AuthServiceTest,AuthControllerTest,PermissionEvaluatorTest test` → 23 通过、0 失败、0 跳过。仅对应本轮后端行；不代表数据库或外部模型全套通过。
- 构建：`flutter build web --no-pub -t lib/main_admin.dart --base-href=/admins/` 成功；静态分析无问题。
- 后端全套真实 MySQL：`mvnw.cmd test`，`PANDORA_MYSQL_TEST=true`、`AI_REAL_MODEL_TEST=false` → 778 项中 777 通过、0 失败/错误、1 外部模型人工验收跳过；隔离库与账号已清理。
- 范围：本轮只更新上述变化场景；未受影响的既有条目与有效历史记录保留。完整验证及限制见 [verify.md](../../changes/refine-calendar-time-admin-scope/verify.md)。
