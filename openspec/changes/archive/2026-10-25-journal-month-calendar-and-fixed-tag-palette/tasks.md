## 实现
- [x] 1. 接通本人按月日志摘要读取和月历首页、日期入口及返回刷新。
- [x] 2. 创建及编辑弹窗改为四列三行固定十二色，移除随机和自定义选色入口。
- [x] 3. 同步主规格与交付说明，保持本轮不运行测试。
- [x] 4. 按最新要求移除日志页任务切换按钮，保留视图任务入口及任务页返回日志，移除月历说明并居中美化历史日志按钮。
- [x] 5. 月历下增加近三天日志摘要和未提交提示，摘要按一屏剩余高度截断并保留原权限入口。
- [x] 6. 修复放大字号下的摘要布局，更新旧编辑器及十二色测试并补充月历行为测试；通过定向回归与静态分析。

## 7. 本轮入口、P2 与 layout 修补（delivered）

> 本组勾选表示代码/测试/截图已交付。按用户最新要求，本地回归与 analyze 不再由本代理执行，执行交 GitHub Actions；不声称 CI 已通过。

- [x] 7.1 移除月历首页“历史日志 · 查看全部”按钮及其可见占位，保留历史列表/全文路由与深链能力；按 `frontend--field-journal` / `日志按月查看历史` / `月历首页无查看全部` 验证：`journal_calendar_page_test.dart` 已交付按钮不存在、月份切换/近三天摘要可用，`journal_navigation_integration_test.dart` 已交付直接路由进入历史列表并保留分页/全文的回归用例；执行交 GitHub Actions。
- [x] 7.2 将月历页眉唯一 person 动作从“查看下级日志”改接共享 `openPeopleLookup`，复用与视图页相同的只读 repository 和 `SessionController`，不新增第二个 person，也不从月历调用旧 `openSubordinates`；按 `frontend--field-journal` / `日志页眉日期与动作` / `从日志页眉查找人员后返回` 与 `frontend--field-navigation` / `日志入口的两个面与入口方向` / `日志页眉不含任务入口`，已交付 `journal_calendar_page_test.dart` 的“日志正式入口唯一人员查找打开PeopleLookupPage，返回保留月份；退出/换账号关闭，不调用旧下级”用例；执行交 GitHub Actions。
- [x] 7.3 将 `JournalNavigator.openJournalRead` 改为可等待并同步所有实现、替身和调用方；阅读页返回后按当前月份重新读取月历/近三天摘要，保留月份和选中，卸载或切换月份后不更新；已交付 `journal_calendar_page_test.dart` 的“已写日期阅读修改返回后等待导航结束并刷新月历摘要，保留月份和选中”Completer 用例。迟到响应/切换月份用例未在本轮声称完成，保留 test-plan 的未勾选映射；执行交 GitHub Actions。
- [x] 7.4 标签保存请求在途时设置遮罩不可关闭并用 `PopScope` 阻断系统返回，禁止取消和重复提交；成功只关闭一次并刷新父列表，失败保留名称/颜色/错误可重试，空闲取消不提交；已交付 `tag_management_test.dart` 两个 Completer 用例；执行交 GitHub Actions。
- [x] 7.5 更新旧“历史按钮/查看下级日志”断言和导航集成入口，补齐 7.2–7.4 的回归测试，不降低无关断言；对应回归用例已交付，执行交 GitHub Actions。
- [x] 7.6 已对改动文件完成一次 `dart format`（16 文件、0 变更），检查正式 test 目录无临时 harness；已生成 430×932/1.0 五周与 360×800/1.3 六周（含滚动后三摘要与固定页眉/底导）及标签 3×4 的当前实现截图到 `../visuals/`，结果/命令/历史失败事实写入 `../implementation-result.md`；本地 analyze/回归不再执行，交 GitHub Actions；保留旧 baseline 作为对照，不把 baseline 冒充修复后截图。
- [x] 7.7 实现月历日期行最小纵向高度：按实际文字尺度至少 48dp 且随字号增长；七列均分可用宽度，不强制 48dp 宽；仅当可用高度低于最小内容高度时正文纵向滚动，普通屏保持一屏；PageHeader/底部导航固定，三条摘要保留。已交付 `journal_calendar_page_test.dart::日格最低高度随字号增大，六周小屏滚动且普通屏一屏`，覆盖 `frontend--field-journal` / `日志首页使用本人月历` / `六周小屏日期行可读且可滚动` 与 `普通屏保持一屏`；执行交 GitHub Actions。
