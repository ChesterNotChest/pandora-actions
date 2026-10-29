# frontend--field-ai 测试覆盖

规格：[spec.md](spec.md)

## 当前场景映射

| Requirement | Scenario | 覆盖状态 | 测试位置与 nodeid/参数 | 验证范围或缺口 |
| --- | --- | --- | --- | --- |
| 呈现客观数据 | 客观数据呈现 | 已覆盖 | ../../../pandora_actions/test/field/ai/field_ai_page_test.dart::呈现任务的时间与状态、以及日志的记录情况 | 页面同时呈现任务时间/状态与日志记录 |
| 呈现客观数据 | 客观数据来自既有记录 | 已覆盖 | ../../../pandora_actions/test/field/ai/ai_analysis_controller_test.dart::首屏读取成功：客观数据由任务与日志算出，报告与报告日期可见 | 数据由任务/日志原料计算，不要求用户录入 |
| 呈现客观数据 | 截止任务计数排版 | 已覆盖 | ../../../pandora_actions/test/field/ai/field_ai_page_test.dart::360x800 亮 1.0x：2×2 等宽排列，无 3+1 孤行、不截断<br>../../../pandora_actions/test/field/ai/field_ai_page_test.dart::360 手机 1.3：大数量计数完整保留（含四位数）<br>../../../pandora_actions/test/field/ai/field_ai_page_test.dart::可用宽度足够时改为单行 4 列 | 360/390、亮/暗、1.0/1.3 参数化；等宽、行数、字号与文本完整 |
| 呈现客观数据 | 按所选自然月呈现完成率 | 已覆盖 | ../../../pandora_actions/test/field/ai/ai_objective_stats_test.dart::分子只计已关闭，分母为进行中 + 已关闭，待审核与已驳回不计入<br>../../../pandora_actions/test/field/ai/field_ai_page_test.dart::切到历史月：任务统计跟着变，报告日期、日志与真实今天不变 | 截止日期归属、分子/分母与页面切换月份一致 |
| 呈现客观数据 | 本人关联任务才计入 | 待复核（跨规格） | 无直接前端测试 | 页面消费适配器给出的本人任务集合；未构造「可见但未关联」任务来证明前端不自行放宽。该过滤由 `backend--task-user` 合同与适配器承载，需跨规格联测 |
| 呈现客观数据 | 不以来源或工作量替代关联归属 | 待复核（跨规格） | 无直接前端测试 | 与上项同源，属后端关联归属口径；前端没有按来源或日志引用自行补集的测试 |
| 呈现客观数据 | 重复关联不重计 | 已覆盖 | ../../../pandora_actions/test/field/ai/ai_objective_stats_test.dart::同一任务重复关联只计一次，不重复放大分子分母 | 重复关联不增加分子/分母 |
| 呈现客观数据 | 切换任务统计月份 | 已覆盖 | ../../../pandora_actions/test/field/ai/field_ai_page_test.dart::切到历史月：任务统计跟着变，报告日期、日志与真实今天不变<br>../../../pandora_actions/test/field/ai/ai_analysis_controller_test.dart::默认当前月；切到历史月只重算任务统计，日志与报告保持原日期 | 月份切换只改任务统计，报告/日志日期不动 |
| 呈现客观数据 | 历史空月份 | 已覆盖 | ../../../pandora_actions/test/field/ai/field_ai_page_test.dart::空月份显示「暂无可统计任务」而不显示 0%，保留报告与日志 | 空月份显示固定文案，不显示 0%，旧内容保留 |
| 呈现客观数据 | 月份选择控件 | 已覆盖 | ../../../pandora_actions/test/field/ai/field_ai_page_test.dart::月份入口是年月选择面板，不使用自由文本录入<br>../../../pandora_actions/test/field/ai/field_ai_page_test.dart::取消月份面板不改变统计月份，也不重新读取 | 带确认年月控件、预选、取消不改、无自由文本 |
| 呈现客观数据 | 切换期间的迟到结果 | 已覆盖 | ../../../pandora_actions/test/field/ai/ai_analysis_controller_test.dart::读取回包前切月：迟到结果不把统计月份改回当前月 | 迟到读取不覆盖用户已选月份 |
| 分析结果分为三个独立板块 | 三个板块 | 已覆盖 | ../../../pandora_actions/test/field/ai/field_ai_page_test.dart::三个板块各有标题，内容分别来自三个固定字段 | 三固定字段、三标题、内容不混段 |
| 默认摘要并独立展开全文 | 初始摘要 | 已覆盖 | ../../../pandora_actions/test/field/ai/field_ai_page_test.dart::初始为摘要：只读到首个要点，其余要点尚未展开 | 初始摘要、其余要点未展开、有板块级展开入口 |
| 默认摘要并独立展开全文 | 摘要取完整首个要点 | 已覆盖 | ../../../pandora_actions/test/field/ai/field_ai_page_test.dart::摘要取完整首个要点：80 字要点不被截断、不加省略号 | 首要点完整原文，不截断、不加省略号 |
| 默认摘要并独立展开全文 | 摘要首条可换行展开 | 已覆盖 | ../../../pandora_actions/test/field/ai/field_ai_page_test.dart::摘要首条点击换行展开，再次点击恢复单行 | 点击摘要换行、板块仍摘要、再次点击恢复单行 |
| 默认摘要并独立展开全文 | 单条要点与单行内容 | 已覆盖 | ../../../pandora_actions/test/field/ai/field_ai_page_test.dart::折叠单行保留横向拖动，轻点仍切换展开状态<br>../../../pandora_actions/test/field/ai/field_ai_page_test.dart::单行内容走单行自动滚动区，多行段落走独立纵向滚动区 | 折叠单行仍可横拖，轻点切换；单行/多行组件分工 |
| 默认摘要并独立展开全文 | 纯段落摘要不伪造条目 | 已覆盖 | ../../../pandora_actions/test/field/ai/field_ai_page_test.dart::纯段落摘要不提供条目交互，单行和多行保持原呈现 | 单行/多行纯段落均无按钮、expanded、条目切换 |
| 默认摘要并独立展开全文 | 同时展开 | 已覆盖 | ../../../pandora_actions/test/field/ai/field_ai_page_test.dart::两个板块可同时展开，职业规划建议不被自动改变<br>../../../pandora_actions/test/field/ai/ai_analysis_controller_test.dart::展开个人画像后再展开近期建议：两个板块同时保持展开 | 页面与控制器均证明板块状态独立 |
| 默认摘要并独立展开全文 | 独立收起 | 已覆盖 | ../../../pandora_actions/test/field/ai/field_ai_page_test.dart::收起其中一个板块：仅该板块回到摘要，其他板块保持展开<br>../../../pandora_actions/test/field/ai/ai_analysis_controller_test.dart::收起其中一个：仅该板块回到摘要，其他板块状态不变 | 只影响本板块 |
| 折叠条目与段落摘要的滚动、换行及溢出 | 单行、段落与溢出沿用既有呈现规则 | 部分覆盖 | ../../../pandora_actions/test/field/ai/field_ai_page_test.dart::折叠单行保留横向拖动，轻点仍切换展开状态<br>../../../pandora_actions/test/field/ai/field_ai_page_test.dart::摘要首条点击换行展开，再次点击恢复单行<br>../../../pandora_actions/test/field/ai/field_ai_page_test.dart::条目展开后换行完整可读且无水平溢出<br>../../../pandora_actions/test/field/ai/field_ai_page_test.dart::纯段落摘要不提供条目交互，单行和多行保持原呈现<br>../../../pandora_actions/test/field/ai/field_ai_page_test.dart::单行内容走单行自动滚动区，多行段落走独立纵向滚动区<br>../../../pandora_actions/test/field/ai/field_ai_page_test.dart::长段落展开后保留完整原文并位于独立纵向滚动区 | 折叠拖动、摘要/全文换行、纯段落无按钮与 expanded、全文独立纵向区及原文完整均有具名页面测试；尚无单独断言摘要预览纵向溢出时“隐藏滚动条外观”的测试，且这些维度由多个测试分别覆盖，故为部分覆盖 |
| 全文采用统一且可完整阅读的层级 | 已有条目内容 | 已覆盖 | ../../../pandora_actions/test/field/ai/field_ai_page_test.dart::展开全文按原文顺序呈现全部条目，摘要替换为全文 | 编号、顺序、原文与摘要替换 |
| 全文采用统一且可完整阅读的层级 | 纯文本与长内容 | 已覆盖 | ../../../pandora_actions/test/field/ai/field_ai_page_test.dart::纯段落字段展开后保留原文段落，不伪造条目小节<br>../../../pandora_actions/test/field/ai/field_ai_page_test.dart::长段落展开后保留完整原文并位于独立纵向滚动区 | 纯段落不伪造条目；长段落完整、独立纵向区 |
| 全文采用统一且可完整阅读的层级 | 条目换行后完整可读 | 已覆盖 | ../../../pandora_actions/test/field/ai/field_ai_page_test.dart::条目展开后换行完整可读且无水平溢出 | 展开后高度增加、全文保留、无水平溢出 |
| 条目可换行展开并再次收起 | 摘要与全文首条共享展开状态 | 已覆盖 | ../../../pandora_actions/test/field/ai/field_ai_page_test.dart::摘要与全文序号 1 条目共享展开状态 | 摘要首条展开后全文序号 1 条目仍展开 |
| 条目可换行展开并再次收起 | 段落先于条目时仍共享正确条目 | 已覆盖 | ../../../pandora_actions/test/field/ai/field_ai_page_test.dart::段落先于条目时仍共享序号 1 条目的展开状态 | 普通段落无条目交互，序号 1 要点共享状态 |
| 条目可换行展开并再次收起 | 全文多个条目同时独立展开 | 已覆盖 | ../../../pandora_actions/test/field/ai/field_ai_page_test.dart::全文多个条目可同时独立展开 | 两条同时展开，收起一条不动另一条 |
| 条目可换行展开并再次收起 | 条目操作不改变板块级状态 | 已覆盖 | ../../../pandora_actions/test/field/ai/field_ai_page_test.dart::条目操作不改变板块级展开状态 | 其他板块与板块级状态不变 |
| 条目可换行展开并再次收起 | 板块收起再展开保留条目状态 | 已覆盖 | ../../../pandora_actions/test/field/ai/field_ai_page_test.dart::板块收起再展开保留条目展开状态 | 摘要/全文首条双向共享，条目 2 状态保留 |
| 条目可换行展开并再次收起 | 折叠条目仍可横向拖动 | 已覆盖 | ../../../pandora_actions/test/field/ai/field_ai_page_test.dart::折叠单行保留横向拖动，轻点仍切换展开状态 | 溢出存在、拖动后 offset 增加、拖动不展开、轻点才展开 |
| 条目可换行展开并再次收起 | 大字号与窄宽下换行不水平溢出 | 已覆盖 | ../../../pandora_actions/test/field/ai/field_ai_page_test.dart::窄宽大字号下展开条目不水平溢出 | 360 宽、1.3 字号、无异常、文本落在区域内 |
| 条目可换行展开并再次收起 | 激活条目不触发请求 | 已覆盖 | ../../../pandora_actions/test/field/ai/field_ai_page_test.dart::条目点击和键盘激活不触发读取或生成请求 | 点击/键盘前后 loadCount、retryCount 不变 |
| 条目展开状态重置与无障碍 | 报告内容变更不继承条目状态 | 已覆盖 | ../../../pandora_actions/test/field/ai/field_ai_page_test.dart::报告原文变化时清空该板块条目展开状态 | 新原文后条目重新折叠，板块展开保持 |
| 条目展开状态重置与无障碍 | 仅报告日期变化也清空条目状态 | 已覆盖 | ../../../pandora_actions/test/field/ai/field_ai_page_test.dart::仅报告日期变化时清空条目展开状态 | 原文不变、日期变化也清空 |
| 条目展开状态重置与无障碍 | 报告缺席后重现不继承旧条目状态 | 已覆盖 | ../../../pandora_actions/test/field/ai/field_ai_page_test.dart::报告缺席后重现不继承旧条目展开状态 | null → 重现后折叠，板块展开保持 |
| 条目展开状态重置与无障碍 | 内容未变刷新保留条目状态 | 已覆盖 | ../../../pandora_actions/test/field/ai/field_ai_page_test.dart::内容未变刷新保留条目展开状态 | 同日期同原文的刷新不重置 |
| 条目展开状态重置与无障碍 | 屏幕阅读器获得 expanded 语义 | 已覆盖 | ../../../pandora_actions/test/field/ai/field_ai_page_test.dart::条目语义提供唯一按钮节点、完整标签与 expanded 状态 | 唯一按钮节点、label 含全文、expanded false→true |
| 条目展开状态重置与无障碍 | 键盘激活条目 | 已覆盖 | ../../../pandora_actions/test/field/ai/field_ai_page_test.dart::条目可由 Enter、Space 与 ButtonActivateIntent 激活且焦点保持 | Enter/Space/ButtonActivateIntent 均切换，焦点保持 |
| 预览与排版不编造分析内容 | 摘要来源 | 已覆盖 | ../../../pandora_actions/test/field/ai/field_ai_page_test.dart::初始为摘要：只读到首个要点，其余要点尚未展开<br>../../../pandora_actions/test/field/ai/field_ai_page_test.dart::摘要取完整首个要点：80 字要点不被截断、不加省略号 | 摘要来自原文首要点，无前端新增结论 |
| 预览与排版不编造分析内容 | 字段缺失不补内容 | 已覆盖 | ../../../pandora_actions/test/field/ai/field_ai_page_test.dart::字段缺失不补内容：缺失板块说明缺失，其他板块照常呈现 | 缺失如实说明，不借用其他板块 |
| 报告日期与异步生成状态如实呈现 | 注明报告日期 | 已覆盖 | ../../../pandora_actions/test/field/ai/field_ai_page_test.dart::报告日期按 YYYY.MM.DD 周X 呈现且星期真实 | 使用 reportDate，星期真实 |
| 报告日期与异步生成状态如实呈现 | 跨午夜落库不改归属日 | 待复核 | 无直接页面测试 | 视图模型不携带 generatedAt，页面层无法改写归属日；该约束由适配器/后端合同保证，需跨规格联测 |
| 报告日期与异步生成状态如实呈现 | 生成中 | 已覆盖 | ../../../pandora_actions/test/field/ai/field_ai_page_test.dart::生成中且无报告：显示生成中，不显示「没有报告」或重试<br>../../../pandora_actions/test/field/ai/field_ai_page_test.dart::生成中且已有旧报告：保留旧报告，明确不是本次结果 | 无旧报告/有旧报告两种生成中 |
| 报告日期与异步生成状态如实呈现 | 无内容 | 已覆盖 | ../../../pandora_actions/test/field/ai/field_ai_page_test.dart::NO_CONTENT：如实显示无内容，不显示没有报告或重试 | 无内容状态如实呈现 |
| 报告日期与异步生成状态如实呈现 | 生成失败如实呈现 | 已覆盖 | ../../../pandora_actions/test/field/ai/field_ai_page_test.dart::生成失败且 canRetry=false：如实呈现旧报告，不出现重试入口<br>../../../pandora_actions/test/field/ai/field_ai_page_test.dart::重试返回失败：旧报告保留，失败提示不冒充成功 | 失败提示与旧报告日期可读 |
| 报告日期与异步生成状态如实呈现 | 当天没有报告 | 已覆盖 | ../../../pandora_actions/test/field/ai/field_ai_page_test.dart::当天没有报告：三个板块如实显示「没有报告」 | 三板块显示没有报告，不编造 |
| 仅本人当日失败生成可按服务端资格重试 | 失败且服务端允许时出现入口 | 已覆盖 | ../../../pandora_actions/test/field/ai/field_ai_page_test.dart::canRetry=true：重试只出现在失败区，进行中禁用，成功后更新报告 | 入口只出现失败区，canRetry 驱动 |
| 仅本人当日失败生成可按服务端资格重试 | 非可重试状态无入口 | 已覆盖 | ../../../pandora_actions/test/field/ai/field_ai_page_test.dart::生成失败且 canRetry=false：如实呈现旧报告，不出现重试入口<br>../../../pandora_actions/test/field/ai/ai_analysis_controller_test.dart::canRetry 为 false 时不发起重试，也不出现资格 | 无资格无入口，控制器不发起 |
| 仅本人当日失败生成可按服务端资格重试 | 重试进行中 | 已覆盖 | ../../../pandora_actions/test/field/ai/field_ai_page_test.dart::canRetry=true：重试只出现在失败区，进行中禁用，成功后更新报告<br>../../../pandora_actions/test/field/ai/ai_analysis_controller_test.dart::重试进行中禁用并防连点 | 按钮禁用、忽略重复触发 |
| 仅本人当日失败生成可按服务端资格重试 | 重试受理但不是已生成 | 已覆盖 | ../../../pandora_actions/test/field/ai/field_ai_page_test.dart::重试受理 IN_PROGRESS：不显示生成成功，保留旧报告<br>../../../pandora_actions/test/field/ai/ai_analysis_controller_test.dart::重试受理 IN_PROGRESS：不把 accepted 当已生成，旧报告保留 | 只显示生成中，不冒充成功 |
| 仅本人当日失败生成可按服务端资格重试 | 后台完成后读取成功 | 已覆盖 | ../../../pandora_actions/test/field/ai/field_ai_page_test.dart::canRetry=true：重试只出现在失败区，进行中禁用，成功后更新报告<br>../../../pandora_actions/test/field/ai/ai_analysis_controller_test.dart::受理后不轮询；之后刷新真实读取成功报告 | 后续读取更新报告与日期 |
| 仅本人当日失败生成可按服务端资格重试 | 重试失败 | 已覆盖 | ../../../pandora_actions/test/field/ai/field_ai_page_test.dart::重试返回失败：旧报告保留，失败提示不冒充成功<br>../../../pandora_actions/test/field/ai/field_ai_page_test.dart::重试动作失败：旧报告保留，显示重试未成功，资格允许可再试 | 旧报告与失败提示保留，资格允许可再试 |
| 仅本人当日失败生成可按服务端资格重试 | 服务端拒绝 | 已覆盖 | ../../../pandora_actions/test/field/ai/ai_analysis_controller_test.dart::服务端拒绝后重新读取资格，入口按最新 canRetry 关闭 | 拒绝后重读资格 |
| 仅本人当日失败生成可按服务端资格重试 | 不轮询 | 已覆盖 | ../../../pandora_actions/test/field/ai/ai_analysis_controller_test.dart::受理后不轮询；之后刷新真实读取成功报告 | 不自动轮询，刷新才读取 |
| 仅本人当日失败生成可按服务端资格重试 | 普通刷新只读 | 已覆盖 | ../../../pandora_actions/test/field/ai/field_ai_page_test.dart::下拉刷新只重新读取现有数据，不发起任何生成 | 刷新只读，不触发重试/生成 |

## 本次规格结构拆分验证

- 时间：2026-10-21T16:01:59+08:00
- 变更：`默认摘要并独立展开全文` 中 401 字符段落逐字移入新 Requirement `折叠条目与段落摘要的滚动、换行及溢出`；原 Requirement 仅增加指向新 Requirement 的交叉引用，原有 7 个场景未改；新 Requirement 增加 1 个场景。
- 原段逐字保留：新位置文本 401 字符，当前出现 1 次，SHA-256 `4b66b744a91fadba800c4a8bff296d669e2550ea8b4097cb3f03a60aefd8e141`，与拆分前记录一致。
- Requirement 正文长度（不含标题与场景）：原 Requirement 316 字符，新 Requirement 401 字符，均不超过 500 字符。
- 主 spec SHA256：`8804764e4c1bfa04f434447da40a2f93659824c94a7c1f40892e3948b894188a`
- 命令与结果：`openspec validate frontend--field-ai --type spec --strict` → valid；`openspec validate --specs --strict` → 49 passed, 0 failed, exit 0；`openspec validate --all --strict` → 49 passed, 0 failed, exit 0（并发归档完成后全部条目均为 spec）。
- 覆盖：新增场景映射到既有 `field_ai_page_test.dart` 具名页面测试；因无单独断言摘要预览纵向溢出时“隐藏滚动条外观”的测试，按部分覆盖记录。
- 限制：本轮未运行 Flutter 全量；下列历史全量结果早于本次结构拆分。

## 最近 Flutter 全量验证（历史）

- 时间：2026-10-21T15:01:45+08:00
- 版本：`9e02c2e`（存在未提交的展示层实现、测试与主规格同步改动）
- 主 spec SHA256：`1b3cf6349b680b0a992f85d53ada2fa9276c7b0c22d7131e733b533c07ed9c23`
- 命令与环境：`E:/flutter/bin/flutter.bat test --reporter expanded`（工作目录 `pandora_actions`，完整输出 `.cache/full-flutter-test.log`）；`E:/flutter/bin/flutter.bat analyze`；`E:/flutter/bin/dart.bat format --output=none --set-exit-if-changed lib test`；`openspec validate --specs`
- 结果：完整测试 **2355 passed, 0 failed**；`flutter analyze` **No issues found**；format **0 changed**；主规格校验 **49 passed, 0 failed**（有 1 条既有长 Requirement 文本警告）
- 限制或尚未运行项：本人关联任务归属、跨午夜 `generatedAt` 两项在前端层无直接场景测试，标记“待复核”；本轮未重跑后端 MySQL 集成测试，也未做真实设备/Web 浏览器手工验收。渲染验收 PNG 仅用于人工查看，不作为自动断言。

## 补充说明

- 本次新增/修改的条目交互场景全部复用 `field_ai_page_test.dart` 的页面级生产组件测试；额外渲染测试位于 `../../../pandora_actions/test/field/ai/ai_report_item_render_test.dart`，输出到工作树 ignored `.cache/ai-report-item-renders/`，不属于上述场景映射。
- 未覆盖/待复核项不是把已有测试记录写成“已证明通过”，而是明确指出当前前端测试无法证明的跨规格约束。

## 2026-10-29 关闭审批补充验证

- 关闭申请进入 TO_BE_CLOSED，不记录完成时间；上级通过进入 CLOSED，驳回恢复 IN_PROGRESS。
- 待关闭不可编辑、替换关联人、修改标签、逻辑删除或重复申请；内容、关联和完成率口径保持一致。
- 首页审核提醒与总表筛选包含待关闭，前端 API 能解析新状态；统计网格支持五状态。
- 证据与运行限制见 `openspec/changes/add-task-close-review/verification.md`；MySQL 迁移与并发用例须在可用测试库执行，不以本地 SQLite 代替。
