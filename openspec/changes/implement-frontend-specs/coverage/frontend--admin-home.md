# Coverage — frontend--admin-home（管理端首页）

> 同步 dev 后的状态（2026-10-17）：目标、日志契约与生成客户端已随上游入库。下文 owner 阶段的“空契约／无生成客户端”描述是实施期历史，不能代表当前仓库；页面 API 绑定、真实联调及已登录最终镜像测量仍按 Q-96 后置。

> 主代理集成记录：本文件保留 owner 的分阶段观察；涉及“待父执行”、早期失败、构建及浏览器限制的旧结论，以 [verification.md](../verification.md) 中后续实际验证为准。真实 API 绑定、业务联调及依赖真实登录态的最终镜像性能测量按 Q-96 后置，不计作已通过。

Owner：`frontend--admin-home` DSH。规格：`openspec/specs/frontend--admin-home/spec.md`（4 Requirement / 11 Scenario）。
任务：`openspec/changes/implement-frontend-specs/tasks.md` §3.1–3.4。
后端合同：`backend--user`、`backend--department`、`backend--team`、`backend--goal`、`backend--journal`、`backend--role-permission`（均只读引用，未改）。
视觉：`standard--frontend-visual-style` + `frontend--design-language` 契约（`core/ui/paper_ui.dart`、`core/theme/app_theme.dart` 实际已发布，按实际签名引用）。

## 1. 交付文件

| 文件 | 内容 |
|---|---|
| `pandora_actions/lib/admin/pages/admin_home_page.dart` | `AdminHomePage`（`const` 可构造，`repository`/`clock`/`greenWallWeeks` 可选注入），工作区内容 + `Scaffold` + 纸面底色 |
| `pandora_actions/lib/admin/features/home/admin_home_models.dart` | `HomeMetricId`（五项，四项计数 + 绿墙）、`MetricState`/`MetricPhase`、`MetricFailure`/`MetricFailureKind`、`JournalDayCount`、`JournalWallRead`、`JournalWallReadException` |
| `pandora_actions/lib/admin/features/home/admin_home_repository.dart` | 应用层端口 `AdminHomeRepository`（五个来源各一读数）、`BackendUnavailable`、`MetricDenied`、`UnconnectedAdminHomeRepository`（显式失败） |
| `pandora_actions/lib/admin/features/home/admin_home_controller.dart` | `AdminHomeController`：五项独立读取/独立失败、刷新保旧值作废旧世代、单项重试、超时、可见性、dispose |
| `pandora_actions/lib/admin/features/home/journal_wall.dart` | 绿墙展示数据：请求窗口 ∩ 服务端声明覆盖、按周对齐网格、按日 0 补齐（仅声明范围内）、重复日期/越界/负数判为读数不可信、`JournalWallScale` 深浅 |
| `pandora_actions/lib/admin/features/home/admin_home_view.dart` | 工作区布局（响应式四/二/单列）、页级「重新读取指标」、来源独立说明、绿墙卡 |
| `pandora_actions/lib/admin/features/home/widgets/metric_card.dart` | 计数卡：名称 + 真实数值 + 来源口径；失败/无权限不显示 0 |
| `pandora_actions/lib/admin/features/home/widgets/journal_wall_card.dart` | 绿墙卡：按日日志量口径、可见范围、不含个人明细、实际窗口与覆盖差异 |
| `pandora_actions/lib/admin/features/home/widgets/journal_wall_grid.dart` | 网格（列=周、行=周一至周日）、格提示（日期 · 条数）、主题色深浅、图例（条数少/多、0 条＝空白格） |
| `.cache/frontend-implementation/contracts/frontend--admin-home.md` | 本页公共面与依赖契约（先于实现发布） |
| `pandora_actions/test/admin/home/*` | 5 个测试文件 + 测试替身（见 §3） |

未修改任何他人文件：`lib/core/**`、`lib/field/**`、`lib/admin/admin_app.dart`、其他 `lib/admin/pages/**`、`pubspec.yaml`、根 `tasks.md`、`QUESTIONS.md`、Git。

## 2. Requirement / Scenario 覆盖

### Requirement「管理端有首页并展示统计信息」

| Scenario | 实现位置 | 验证证据 | 状态 |
|---|---|---|---|
| 登录后进入首页 | `admin_home_page.dart`（路由 `/` 由 admin-shell 绑定）；`admin_home_view.dart` 五项同屏 | `admin_home_page_test.dart`「五项都在…」「显示五项真实数值…」（标签 `在岗人数/部门数/团队数/目标数/绿墙` 各 1 处） | 页面完成；**路由接线待 admin-shell**（外部依赖 D2） |
| 不展示任务统计 | `HomeMetricId` 只有五项；`admin_home_view.dart`/卡片/绿墙文案不含任务与效率口径 | `admin_home_models_test.dart`「恰好是规格规定的五项…」（禁止词 `任务/效率/完成率/占比`）；`admin_home_page_test.dart` 在默认端口态与就绪态各做一次 `find.textContaining('任务'/'效率'/'完成率'/'进行中'/'已关闭') findsNothing` | 通过（控件级） |

### Requirement「首页各指标取自各自实体的真实计数」

| Scenario | 实现位置 | 验证证据 | 状态 |
|---|---|---|---|
| 离职者不计入在岗人数 | 端口契约 `readActiveHeadcount`（**实现口径**：排除标记 `DISABLED` 的用户记录）+ 卡面**业务口径**「在岗员工人数；离职人员不计。」 | `admin_home_models_test.dart` 断言业务口径含「在岗」「离职」并扫描产品文案不得出现 `DISABLED`/逻辑删除/聚合/记录数/东八区/OpenAPI 等术语；`admin_home_page_test.dart` 断言卡面文案与真实数值渲染（计数由 `backend--user` 提供，客户端不做换算） | 客户端就绪；真实排除逻辑属后端（外部依赖 D1） |
| 空集合显示零 | `MetricState.ready(0)` 与失败严格区分；`AsyncRegion.phase = ready` | `admin_home_controller_test.dart`「五项各自读取一次，真实零显示 0 而不是暂不可用」；`admin_home_page_test.dart`「显示五项真实数值，真实零显示 0」 | 通过（单元 + 控件级） |
| 已归档目标仍计入目标数 | 端口契约 `readGoalCount`（**实现口径**：只计未逻辑删除，归档是状态）；卡面**业务口径**「现有目标数；已归档目标仍计入，已删除目标不计。」 | `admin_home_controller_test.dart`「目标数按来源读数原样呈现，不做客户端加减」（42→43 只随来源变化）；`admin_home_models_test.dart` 断言业务口径含「已归档」「仍计入」 | 客户端就绪；归档计数属 `backend--goal`（外部依赖 D1） |

### Requirement「绿墙按业务日期聚合真实日志量」

| Scenario | 实现位置 | 验证证据 | 状态 |
|---|---|---|---|
| 当天重写不重复计数 | 端口契约（服务端按「创建人 id + 日期」唯一键聚合）；客户端**不求和**：同一业务日期多个值判为读数不可信 | 单元：`journal_wall_test.dart`「同一业务日期多个值：抛异常而不是求和」、`admin_home_controller_test.dart`「同一业务日期出现多个值按不可信处理：不求和、不重复计数」；控件：格数 = 显示窗口天数（84/32/13 三例） | 客户端防重复就绪；服务端唯一键属 `backend--journal`（外部依赖 D1） |
| 软删记录不计 | 端口契约（**实现口径**：只计未逻辑删除且已保存原文）；卡面**业务口径**「每天保存的日志数……同一个人同一天只计一次」 | `admin_home_page_test.dart` 断言绿墙卡渲染业务口径文字「一格代表一天」「同一个人同一天只计一次」 | 客户端呈现就绪；过滤属后端（D1） |
| 不暴露个人明细 | 端口只返回 `JournalDayCount(businessDate, count)`；每格提示仅「日期 · 条数」；无明细/作者入口 | `admin_home_page_test.dart`：32 个格子提示全部匹配 `^\d{4}\.\d{2}\.\d{2} 周[一二三四五六日] · \d+ 条$`，并断言绿墙卡业务文案「不含任何人的日志原文或作者信息」 | 通过（控件级 + 类型边界） |
| 格的深浅只反映真实量 | `JournalWallScale`（`0.18 + 0.82·log(1+count)/log(1+max)`，对真实条数严格单调）；颜色由主题 `surface→mint` 插值 | `journal_wall_test.dart`「0 条为空白格；只有真实条数决定深浅且严格单调」「两个不同条数一定得到不同深浅」；`admin_home_page_test.dart` 最大值为 1、次之更浅；浅深主题各自取主题角色 | 通过（单元 + 控件级） |
| （绿墙说明，Requirement 正文） | `journal_wall_card.dart` 三段常驻说明 + 实际窗口行 + 覆盖差异行 + 图例（无等级名/效率评价） | 控件测试断言按日口径、同人同日只计一次、不含明细、可见范围、显示窗口与「最近 12 周」 | 通过 |
| （可见范围按 `jrnl` 不扩大，Requirement 正文） | 窗口由页面给出、数据由服务端按其查看范围返回；`MetricDenied` → 该项「没有查看权限」，其余项照常 | `admin_home_controller_test.dart`「绿墙被权限拒绝时只影响绿墙」；`admin_home_page_test.dart`「绿墙无权限只影响绿墙」；卡面写明「页面不扩大该范围」 | 客户端就绪；权限判定属服务端（D1） |

### Requirement「首页统计跨模块聚合且不建立统计表」

| Scenario | 实现位置 | 验证证据 | 状态 |
|---|---|---|---|
| 计数责任留在来源表 | 端口五个方法一对一映射来源模块；控制器只在读取时聚合；无持久化/缓存代码 | `admin_home_models_test.dart` + 端口文档；`admin_home_repository.dart` 无存储、无序列化、无端点；`admin_home_controller_test.dart` 每项独立读取一次 | 通过（结构 + 单元） |
| 单项来源失败 | 每项独立 `try/catch` → 该项 `failed/denied`，其余照常；`AsyncRegion` 显示「暂不可用」+ 数据区重试 | 单元：「团队数失败时只有该项暂不可用，其余照常显示真实数据」「读数为负数按不可信处理」；控件：「单项来源失败只影响该项…」并断言失败卡不显示 0；「单项失败后的数据区重试入口接到该指标」（调用 `AsyncRegion.onRetry` 后恢复真实值） | 通过（单元 + 控件级） |

## 3. 测试与命令

| 文件 | 覆盖 |
|---|---|
| `test/admin/home/admin_home_models_test.dart` | 指标集合与禁词、**产品文案禁术语扫描**、**五项业务口径断言（谁计谁不计）**、`MetricState` 语义、失败文字（业务语言）、默认未连接适配器五路显式失败、每日读数类型 |
| `test/admin/home/journal_wall_test.dart` | 按周对齐网格（13 列 / 84 格 / 7 空位）、按日补齐 0、覆盖交集、重复日期/负数/越界/倒置判不可信、深浅单调与空窗口 |
| `test/admin/home/admin_home_controller_test.dart` | 五项独立读取与失败隔离、真实零、绿墙窗口（84 天 + 东八区换算 + 周数夹取）、覆盖更窄、刷新保旧值、过期响应丢弃、单项重试、超时、失败项刷新回读、可见性取消与补读、dispose 后不回写 |
| `test/admin/home/admin_home_page_test.dart` | `const` 构造与可选注入、默认端口全部「暂不可用」且无 0/无任务统计、**四项卡面业务口径文案就位 + 产品文案禁术语扫描**、五项真实数值与真实零、单项失败隔离、绿墙权限拒绝、绿墙按天渲染与格提示（业务口径文案 + 统计范围 + 真实覆盖缺口提示 + 空窗口）、浅深主题取色（等主题过渡结束后比对角色色）、读取中与超时后按区域读 `AsyncRegion.phase`、刷新按钮交互、数据区重试交互、宽窄布局、窄屏 + 1.6 倍字号不溢出 |
| `test/admin/home/fake_admin_home_repository.dart` | 测试替身（返回值/异常/闸门/请求计数）——**仅测试**，生产默认端口仍是 `UnconnectedAdminHomeRepository` |

### 自检执行结果（本代理真实运行，非"父待跑"）

命令（workdir `E:\AI\pandora-actions`）：

```
python .cache/frontend-implementation/self_check.py frontend--admin-home
```

helper 内实际执行的两条命令、退出码与结果（**最终一次运行 = 文案审查后的当前源**）：

| 检查 | 命令 | 退出码 | 结果 |
|---|---|---|---|
| analyze | `flutter analyze --no-pub lib/admin/features/home lib/admin/pages/admin_home_page.dart test/admin/home` | **0** | `No issues found! (ran in 2.5s)`（3 items） |
| test | `flutter test --no-pub --concurrency=1 --timeout=30s test/admin/home` | **0** | **`+62 All tests passed!`** |

格式化（仓库格式门禁）：

```
cd pandora_actions
dart format --output=none --set-exit-if-changed lib\admin\features\home lib\admin\pages\admin_home_page.dart test\admin\home   # 首查：11/14 需改，退出码 1；文案轮后：2 个需改
dart format                                       lib\admin\features\home lib\admin\pages\admin_home_page.dart test\admin\home   # 已格式化
dart format --output=none --set-exit-if-changed lib\admin\features\home lib\admin\pages\admin_home_page.dart test\admin\home   # 复检：0 changed，退出码 0
```

日志与机器可读结果（UTF-8）：

- `.cache/frontend-implementation/self-check/frontend--admin-home/analyze.log`
- `.cache/frontend-implementation/self-check/frontend--admin-home/test.log`
- `.cache/frontend-implementation/self-check/frontend--admin-home/result.json`：`checks[0].exit_code = 0`、`checks[1].exit_code = 0`，
  结束时间 `2026-10-16T18:49:05Z`（本地 2026-10-17 02:49），`source_hashes_before == source_hashes_after`
  （14 个本页文件逐一同哈希，运行期间未被改动 —— 这份结果对应当前源）。

用例分布（由 `test.log` 逐条统计，合计 62）：

| 文件 | 通过 |
|---|---|
| `admin_home_controller_test.dart` | 22 |
| `admin_home_models_test.dart` | 11 |
| `admin_home_page_test.dart` | 14 |
| `journal_wall_test.dart` | 15 |

**五次运行的真实序列（同一 helper，不隐瞒中间失败）**：

1. 第 1 次：analyze 退出码 0；test 退出码 1 —— 原因**不在本页代码**：`lib/core/ui/paper_hint.dart`
   （owner：frontend--design-language）当时正被编辑，`The getter 'axis' / 'fadeExtent' isn't defined for the type
   '_OverflowEdgeFadeState'` 使 `admin_home_page_test.dart` **整体编译失败**（同次运行中不依赖 `paper_ui` 的
   47 条逻辑用例已全部通过）。本代理**未改**该文件、**未加** `ignore`、**未**删或绕过任何断言；
   只读观察其写入时间 02:23:01，内容已声明 `axis`/`fadeExtent`，等待稳定 2 分钟后重跑。
2. 第 2 次：analyze 0 / test 0（`+61 All tests passed!`），随后执行格式化。
3. 第 3 次：analyze 0 / test 0（`+61`），源哈希前后一致。
4. 第 4 次（文案轮改动后）：analyze 0；test 1 —— 又是**公共依赖在途**：`lib/core/ui/pull_to_refresh.dart`
   （同一 owner）重构中，`Required named parameter 'metrics' must be provided` 与 `Undefined name '_dragging'`
   使 `admin_home_page_test.dart` 编译失败（其余 48 条用例通过）。本代理用 `dart analyze lib/core/ui`
   只读观察到 9 条问题，随后轮询到其变为 `No issues found!` 才重跑，未改其文件。
5. 第 5 次（当前源，即上表）：analyze 0 / test 0（`+62 All tests passed!`），源哈希前后一致。

### 用户可见文案规则（主代理文案审查后固化）

| 位置 | 文案（业务口径） | 技术口径（仅留在契约/coverage，不进产品） |
|---|---|---|
| 在岗人数 | 在岗员工人数；离职人员不计。 | `backend--user` 排除标记 `DISABLED` 的记录数 |
| 部门数 | 现有部门数；已删除部门不计。 | `backend--department` 未逻辑删除记录数 |
| 团队数 | 现有团队数；按团队个数计，成员多少不影响；已删除团队不计。 | `backend--team` 按团队记录计数，不因成员关系重复 |
| 目标数 | 现有目标数；已归档目标仍计入，已删除目标不计。 | `backend--goal` 未逻辑删除计数，归档是状态 |
| 绿墙 | 每天保存的日志数；一格代表一天，颜色越深表示当天越多；同一个人同一天只计一次；只显示每天总数，不含任何人的日志原文或作者信息；深浅不代表考核或评价；只统计你有权查看的范围。 | `backend--journal` 按服务端东八区业务日期聚合、同人同日唯一键、`jrnl` 查看准则 |
| 统计范围行 | 统计范围：<起>–<止>（最近 N 周，含今天）。 | 请求窗口 = 最近 `greenWallWeeks × 7` 天（实现选择） |
| 覆盖缺口行（真实缺口提示，保留） | 数据只覆盖了部分日期：未覆盖的日期不显示为 0，也不计入统计。 | 显示窗口 = 请求窗口 ∩ 服务端声明覆盖范围 |
| 空窗口行 | 这段时间没有保存日志：以上各天的日志数都是 0。 | `JournalWallData.maxCount == 0` |
| 未接入失败 | 后端数据接口尚未接入，该指标暂不可用；不会显示模拟数据。 | 业务 OpenAPI 为空（Q-96），默认适配器抛 `BackendUnavailable` |

- 测试同时固化两侧：`admin_home_models_test.dart`/`admin_home_page_test.dart` 有**产品文案禁术语扫描**
  （`DISABLED`/逻辑删除/聚合/记录数/东八区/OpenAPI 不得出现），业务断言（谁计谁不计、同人同日只计一次、
  不含个人明细、只统计有权查看范围、真实覆盖缺口提示）全部保留。

### 本轮职责边界说明

- 用户 API 绑定仍暂定：默认端口为 `UnconnectedAdminHomeRepository`（真实 `BackendUnavailable`），
  **无任何 Mock 生产数据**；测试替身仅在 `test/admin/home/fake_admin_home_repository.dart` 中使用。
- Q-97（表单字段可空/长度/密码口径）**不适用于本页**：本页只有只读指标与一个重读动作，没有输入表单，
  因此不存在自行推断的长度/强度校验；页面不新增未确认限制。
- 未恢复 `backend-contract-source.json`；未执行 Git / 部署；未新增子代理。

### 父首轮静态检查（快照 `.cache/frontend-implementation/diagnostics/frontend--admin-home.log`）的处理

| 快照条目 | 类别 | 当前源处理 |
|---|---|---|
| `admin_home_page.dart:6/7/8` `uri_does_not_exist`（三个 `features/home/*` 相对导入） | error | 已改为 `../features/home/...`，并顺带消除由它引起的 7 条 `undefined_*` / `undefined_method` 级联错误 |
| `admin_home_controller.dart:33` `prefer_initializing_formals` | info | 私有字段改名 `_readTimeout` → `_timeout`（构造参数名 `readTimeout` 与公开 getter 不变），不再构成同名 `field = parameter` |
| `admin_home_models.dart:157/163/168` `prefer_initializing_formals` | info | `MetricState.ready/failed/denied` 的形参改名 `resolvedValue` / `reason`；**保留** `ready` 只接受非空 `T`、`failed/denied` 必须有 `MetricFailure` 的严格类型，不改成 `this.value`（那会允许 `ready(null)`） |

- 修复只落在本页所有权文件内，未改其他 owner 文件；未新增 `// ignore`、未放宽 `analysis_options.yaml`、未删除任何检查。
- 快照之外的条目以**当前源**为准：本代理未执行 `flutter analyze`，修复后的完整结果仍需父复跑确认（见上文命令）。

### 父真实运行 `.cache/frontend-implementation/independent-pages-test.log` 的处理（控件测试 3 条）

本页在该次运行中的其余用例全部通过（控制器、模型用例均在 `+` 序列中通过；日志里本页仅 3 条 `[E]`）。
注意：该日志快照中未出现 `test/admin/home/journal_wall_test.dart`（可能不在该次选取范围内），复跑请带上整个目录。

| 失败用例 | 根因（对当前源复核） | 处理 |
|---|---|---|
| `显示五项真实数值，真实零显示 0`（日志第 105 行） | 页级常驻说明段「各项指标由对应来源分别读取并各自计数；**单项暂不可用**不影响其余指标……」被全文 `find.textContaining('暂不可用') findsNothing` 命中；不是状态判断错误 | ① 按父意见移除该**统计实现解释**段（业务口径说明保留在各卡片上，绿墙说明按规格保留）；② 测试改为按区域定位状态，不再用全文匹配 |
| `读取中如实呈现，不预告数值`（日志第 339 行） | 同上（同一段常驻文字） | 同上；并把读取中/超时后的断言改为读 5 个区域的 `AsyncRegion.phase`（loading → failed）+ 区域内的状态文字，不做全文匹配 |
| `浅深主题下格的深浅都取自当前主题角色`（日志第 321 行） | **不是绿墙日期/标尺/主题角色的 bug**：`MaterialApp` 用 `AnimatedTheme`（默认 200ms 线性）过渡主题，用例只推进了 6×16ms=96ms，采到两套色板的插值色（实测 `t≈0.48`：预期 dark mint r=0.30196，实采 0.62212，正好是 `lerp(lightMint, darkMint, 0.48)`） | 取色前把主题过渡推完（+300ms 再补一帧）；断言仍精确比对 `AppColors.light/dark.mint`，不改成插值实测值；另加「浅深两色必须不同」防硬编码 |

测试改造（`test/admin/home/admin_home_page_test.dart`）：

- 新增 `_regionOf(label)`、`_phaseOfRegion(tester, label)`、`_expectPhaseInAllRegions(tester, phase)`、
  `_expectNoStateInAnyRegion(text)`、`_expectStateInAllRegions(text)`：状态一律在**具体卡片/绿墙卡内部**断言，
  避免正文同名词汇干扰。
- 绿墙口径、窗口、覆盖差异与空窗口说明的断言全部限定在 `JournalWallCard` 内。
- 本轮**未改**任何逻辑文件，也未改已通过的 47 条逻辑测试；改动仅在
  `lib/admin/features/home/admin_home_view.dart`（移除实现解释段）与该控件测试文件。

## 4. 真实剩余与外部依赖

| 编号 | 事项 | 影响 | 状态 |
|---|---|---|---|
| D1 | 业务 OpenAPI 为空（Q-96）：五个来源的真实计数与绿墙按日聚合**无真实端点**；父转达**用户已明确暂缓 API 绑定** | 暂缓不阻断本页逻辑实现与归档，但真实适配与联调**仍未完成**；生产默认端口保持显式 `BackendUnavailable`，**禁止 Mock 生产数据**，五项显示「暂不可用」 | 页面逻辑就绪；真实绑定暂缓（属服务端派生契约） |
| D2 | admin-shell 绑定 `/` → `AdminHomePage`，并给工作区有界高度 | `AdminHomePage` 已按 `const XxxPage({super.key, ...})` 与只写工作区内容的约定实现；本页自带 16 内边距，外壳 `AdminWorkArea` 另有 24 边距，集成时可保留（内层留白） | 待 admin-shell 接线 |
| D3 | design-language 的 `paper_ui.dart` / `app_theme.dart` 于本次实现期间发布 | 已按**实际文件签名**引用（`AsyncRegion.phase/onRetry(denied/error/loading/minHeight/isRefreshing)`、`PaperCard`、`PaperButton`、`PaperGlyph.refreshHint`、`AppTheme.colors/text`、`AppSpace/AppRadius/AppStroke/AppDate`）；若其再次改动签名，本页只需跟随编译修正 | 已对齐，仍有跟随风险 |
| D4 | 管理端可见性 API 未定义 | 控制器已提供并测试 `setVisible`（不可见即取消在途、不留加载态；再次可见只补读未就绪项）；当前页面只在首次构建读取一次，不轮询 | 可选接线（非阻塞） |
| D5 | 绿墙窗口为**实现选择**：最近 12 周（84 天，含东八区当天），窗口可配置（1–26 周） | 页面写明实际窗口与服务端声明覆盖的交集；不冒充任何额外统计口径 | 需父/需求方确认（若非 12 周只改 `greenWallWeeks`） |
| D6 | 聚合读数若被 `standard--api-read-pattern` 分页或限长 | 端口要求适配器合并/声明实际覆盖范围（`JournalWallRead.from/to`）；页面只显示「请求窗口 ∩ 声明覆盖」，未覆盖日期不补 0（有测试）；分页合并不在页面做 | 适配器实现时遵守（D1 之后） |
| D7 | core 已发布统一失败类型 `lib/core/errors/app_failure.dart`（`AppFailure`，文档明确「不得各自定义异常类型」） | 本页端口当前用自己的 `BackendUnavailable` / `MetricDenied` 表达「未连接 / 权限拒绝」。对齐方式已确认且很小：`BackendUnavailable` → `AppFailure.backendUnavailable()`、`MetricDenied` → `AppFailure.forbidden()`，控制器按 `FailureKind` 映射（`forbidden/unauthorized/admission*` → 无权限；`backendUnavailable` → 暂不可用；`timeout` → 超时；`cancelled` → 已取消；其余 → 读取失败）。不改对齐的后果：未来真实适配器抛 `AppFailure.forbidden()` 时只会显示「读取失败」而不是「没有查看权限」 | **本轮未改**（父正在跑逻辑测试，避免中途改测试源；且 API 绑定已暂缓）；请父确认后我可单独一轮完成，改动仍只在本页文件内 |
| D8 | admin-shell 契约要求：管理端请求因职位降级被拒时，页面调用 `AdminSessionScope.reportAdmissionDenied(context, AdminDenialReason.downgradedToEmployee)` | 本页控制器内部消化读取失败、不持有 `BuildContext`；真实请求出现「准入被拒」时才可触发。接入方式：控制器把「准入被拒」与普通失败分开暴露，页面在监听回调里上报 | 待 API 绑定 + shell 接线；当前无真实请求，无法触发（不伪造该路径） |

## 5. Pending decisions（报父，不擅自改需求）

1. 启动提示「task_detail 主类需 `required String taskId`」与 `frontend--field-navigation` 已发布契约
   `const TaskDetailPage({Key? key, required String id, FieldRepository? repository})` 参数名不一致；
   task_detail 不属本页所有权，请父与该 owner 统一（本页按 field-navigation 契约理解）。
2. 绿墙窗口取值（D5）与「服务端覆盖不足时是否降级为更短窗口」目前按交集呈现 + 文字说明，
   未猜服务端能力；若需求方要求固定窗口或补齐 0 到整窗，需要新增服务端读数保证。
3. 首页是否需要页级「重新读取指标」入口（本实现提供，用于次日/权限变化后重读）。
   规格未要求刷新入口；该按钮在内容区、不在页眉，若父认为多余可移除而不影响其它 Requirement。
4. 指标卡与绿墙格均为只读，不做点击下钻（规格未要求，且绿墙明确禁止暴露单条明细）；
   到人员/组织/目标/任务页的入口由 admin-shell 左侧导航承载。若需求方要下钻，需另行确认并新增规格。
5. D7（统一失败类型 `AppFailure`）与 D8（准入被拒上报 shell）本轮**未改**：前者是为不打乱父正在进行的
   逻辑测试，后者在无真实请求时不可触发。两者都不影响本页现有 Requirement 的呈现与失败语义
   （未连接 → 暂不可用、权限拒绝 → 无权限、真实零 → 0，均有测试）。

## 6. 证据分级说明

- **本代理真实执行（最高一级，见 §3「自检执行结果」）**：
  `flutter analyze --no-pub <本页 3 个路径>` 退出码 **0**（`No issues found!`，2.5s）；
  `flutter test --no-pub --concurrency=1 --timeout=30s test/admin/home` 退出码 **0**（**+62 All tests passed!**，约 4s）；
  `dart format --set-exit-if-changed`（本页路径）退出码 **0**（0 changed）。
  日志：`self-check/frontend--admin-home/{analyze.log,test.log,result.json}`；运行期间本页源哈希前后一致。
- 已具备的其它证据：代码结构证据 + 单元/控件测试源码；父首轮静态检查诊断快照（14 条，已在当前源修复）；
  父真实运行 `admin-home-logic-test.log`：+47 All tests passed；父真实运行 `independent-pages-test.log`：
  本页 3 条控件用例失败（已按上表修复根因，本代理重跑 62/62 通过）。
- **未具备**：release 构建、浏览器与设备运行证据、真实接口联调（API 绑定暂定）。
  这些未执行项不得以本文件或"测试通过"代替，属父集成与契约到位后的验收范围。
- 期间两次失败均为**其他 owner 公共依赖的在途编译错误**（`lib/core/ui/paper_hint.dart`、`lib/core/ui/pull_to_refresh.dart`，见 §3）；
  本代理未修改那些文件、未绕过断言，只读观察 + 轮询到其可编译后重跑通过。

## 7. 修订记录

| 轮次 | 内容 |
|---|---|
| 首轮实现 | 交付页面、端口、控制器、绿墙与测试；发布契约与 coverage |
| 首轮验收修复（父诊断快照） | 修 `admin_home_page.dart` 三个相对导入（error，含级联）；清 `prefer_initializing_formals` 4 条（info，仅改私有字段/形参名，公开签名与严格类型不变）；按「API 绑定暂缓」更新 D1 与证据分级 |
| 第二轮（父真实运行控件测试） | 移除页级统计实现说明段（保留必要业务口径）；控件测试改为按区域读状态（`AsyncRegion.phase` + 区域内文字定位），不再用全文匹配；主题取色用例补等 `AnimatedTheme` 过渡后取色；逻辑文件与已通过逻辑测试未改 |
| 第三轮（shell 恢复后本代理自验） | 运行 `self_check.py frontend--admin-home` 三次并如实记录：① 首次 analyze 0 / test 1，唯一失败是 design-language 的 `lib/core/ui/paper_hint.dart` 被其 owner 编辑中的瞬时编译错误（本页逻辑 47 条已过），本代理未改该文件、未绕过断言；② 其 owner 修复后重跑 analyze 0 / test 0（+61 全通过）；③ 按仓库格式门禁 `dart format` 本页 14 个文件（11 个需改 → 已改 → 复检 0 changed），格式化后第三次运行 analyze 0 / test 0（+61），`result.json` 源哈希前后一致。coverage 新增 §3 自检执行结果、§6 证据升级、"Q-97 不适用本页 / 无 Mock / 未恢复 backend-contract-source.json" 说明 |
| 第四轮（主代理文案审查后本代理执行） | 用户可见文案改为业务口径：五项 `sourceNote`（在岗员工/离职不计、已删除部门不计、按团队个数计、已归档仍计入、每天保存的日志数）；绿墙卡口径/边界/权限三行与统计范围行、真实覆盖缺口行、空窗口行；未接入失败文案改为「后端数据接口尚未接入……不会显示模拟数据」。技术口径（`DISABLED`、逻辑删除、东八区、聚合、OpenAPI）全部保留在端口契约与 coverage，不进产品。测试同步更新且未删任何业务断言：models 新增「业务口径断言 + 产品文案禁术语扫描」；page 断言四项卡面文案、绿墙业务文案、统计范围、覆盖缺口提示，并扫描实现术语。格式化后运行 `self_check.py frontend--admin-home` → analyze 退出码 0、test 退出码 0（**+62 全通过**），源哈希前后一致 |
