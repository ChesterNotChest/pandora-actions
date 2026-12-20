# Plan Review

## Review Record

- Change: optimize-admin-web-loading
- Reviewer: fresh-context independent reviewer（独立上下文评审者，只读；本轮未沿用既有 review 结论，非计划作者）
- Access: read-only; this file is the only write（未改代码、任务勾选、spec、test-plan、design；未提交、未 push；未启动子代理）
- Reviewed plan: proposal.md, specs/frontend--client-entrypoints/spec.md, specs/standard--self-contained-build/spec.md, specs/standard--backend-admin-web-hosting/spec.md, design.md, test-plan.md, tasks.md（tasks 仅核对映射和落点，不判断勾选状态或实现完成）
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only（仅计划）；实现完成、测试执行和归档就绪不在本次范围。未读取 accounts(1).md、outputs/ 或凭据；OSS review 与 OSS 文件未改动。
- 完整性与校验：`openspec validate optimize-admin-web-loading --strict` 通过；3 份 spec 共 25 个 Scenario，test-plan 25 个 Scenario、76 条映射，每个 Scenario 至少有一条映射，场景名未丢失。
- 本轮三项修正确认：① `test-plan.md:223` 已改为“真实浏览器业务覆盖由 `adminFontBusinessCoverage`”，并保留 `businessWidgetsKeepManifestFallbackThroughAppThemeText` 的独立真实业务 widget/theme 断言；② `design.md:85` 已加入 `preparation_concurrency / preparationDownloadConcurrency` case 与 `--scenario-case preparation_concurrency` 命令；③ `test-plan.md:26` 已补字体、静态资源、代码三阶段请求窗口“上一阶段结束不晚于下一阶段开始”的不重叠断言。`AppTheme.text(context)` 的 D1 设计、test-plan 映射和 tasks 1.3 均存在；相关源仅用于确认接口可实现，不作为实现验收。

## Findings

### Blocking

- **`design.md:99` 仍用排他的“只由 `adminFontBusinessCoverage`”描述真实业务覆盖，和新增的 `businessWidgetsKeepManifestFallbackThroughAppThemeText` 及其独立真实业务 widget/theme 断言冲突。** 该段把真实人员详情、组织查找、审计长文本、Tooltip、共享人员页及 IME 全部归给 `adminFontBusinessCoverage`，并只补了 `fourWeightAxisUsesManifestFallback` 的 textTheme 轴断言，没有给 `businessWidgets…` 的 `AppTheme.text(context)`/真实人员页/按钮/详情浮层/员工端边界留出位置；但 `design.md:28`、`test-plan.md:222-223`、`tasks.md:12` 均要求该测试独立覆盖真实业务 widget/theme。修正：把 `design.md:99` 改成“真实浏览器业务覆盖由 `adminFontBusinessCoverage`；真实业务 widget/theme 覆盖由 `businessWidgetsKeepManifestFallbackThroughAppThemeText`（经 `AppTheme.text(context)`）”，并明确员工端无 admin fallback；不要保留“只由”的排他表述。

### Non-blocking

无。

## Verdict

VERDICT: REVISE

## 2026-12-20 历史收尾

## 逐 Requirement 处置

### frontend--client-entrypoints

- **管理端以发布构建加载当前页面所需资源（MODIFIED）— 纳入。** 现有代码已实现首个登录帧前读取字体清单、登录可用后启动唯一后台准备、业务页仅在准入与全量准备完成后渲染；合入该更新并保留既有同源预压缩/缓存约束。
- **登录可用后一次性准备完整工作区静态资源（ADDED）— 纳入。** 当前 `AdminWorkspacePreparationController`、`AdminWebFontRegistry`、`AdminStaticResourceQueue` 与 `AdminPageBindings.codePreparation` 已实现登录首帧后启动、同文档复用 Future、并发上限 2、分批调度、省流/隐藏暂停、准入后必需与显式重试。
- **工作区渲染前通过统一准备关口（ADDED）— 纳入。** `AdminWorkspacePreparationGate` 已在业务路由与外壳关口显示循环动画和“正在准备工作区”，失败提供重试，ready 直接进入；保留既有准入拒绝/失效处理。
- **管理端页面代码分块并保持路由行为（ADDED）— 纳入并按当前基线表述。** 当前业务路由已扩展为包含客户导入的 8 条业务路径，全部 deferred 导入并统一批次 `loadLibrary`；合入时未写死过时数量，保留深链、刷新、返回与准入语义。
- **图片及可见资源渐进下载（ADDED）— 纳入。** 当前运行时清单只将构建静态 image/other 纳入准备队列，校验字节与 SHA-256，不提前解码，不包含私有头像或业务数据。
- **首屏优化使用同条件前后对照（ADDED）— 跳过。** 该条核心是尚未执行的新旧同条件冷暖实测、`compareBaseline`/`versionSwitchAndRollback` 与预算/验证承诺；当前浏览器工具未实现这两个 case，5.1/5.2 也未执行。按用户批准作为历史收尾记入 tasks.md，不把未执行承诺写入主规格；主规格既有预算与浏览器验收条款保持原样。

### standard--backend-admin-web-hosting

- **内容版本静态资源直接复用浏览器缓存（ADDED）— 纳入。** 当前 `AdminWebConfig` 对实际 `web-<sha256>/` 字体、`code/<sha256>/` 主程序/part、`canvaskit/<sha256>/` 引擎组返回 `public, max-age=31536000, immutable`，稳定入口/清单重校验，私有与缺失资源不套用长期缓存；已进入主规格。
- **稳定资源地址重校验且缓存不阻碍版本更新（MODIFIED）— 纳入修订并保留更新条款。** 采用 delta 对稳定集合的准确表述（主程序/part/引擎内容哈希对象不再归入稳定集合，稳定字体/图标继续重校验），并把“字体目录不等于内容哈希”场景更新为当前仍稳定的 MaterialIcons/CupertinoIcons/FontManifest；未覆盖后续已存在的“内容版本字体分片复用缓存”、预压缩协商、最终镜像验收等主规格条款。

### standard--self-contained-build

- **Web 字体按实际字形需求加载（MODIFIED）— 纳入并替代旧描述。** 当前构建已由“4 MiB 首屏 + 按缺字空闲加载”演进为“≤512 KiB 首屏小字库 + 登录后后台一次性下载并分批注册全部规范分片”，完整字库注册是进入业务页面的前提；同步覆盖构建校验失败措辞与未映射源字符落在可达分片的行为。
- **字体拆分以入口可见用字为边界（ADDED）— 纳入。** 当前 `prepare_web_fonts.py` 使用登录/准备允许列表与可见文案，不扫描全工程；分片互不重叠覆盖完整源字体和 100–900 轴，候选 URL 归并去重，主题通过显式 fallback 接入，注册后已在显示文字原位重排。
- **引擎及代码分块使用实际内容版本（ADDED）— 纳入。** 当前构建为 CanvasKit 组、主程序与每个 part 生成独立内容哈希路径，bootstrap 精确映射，运行时清单闭合，deferred loader 保留最多 2 个在途、去重、CSP nonce、priority 与 SDK 重试参数；图片维持稳定地址重校验。

## 历史任务与验收处置

- 1.1、1.2、2.1、2.2、3.1、3.2、4.1 保持原已完成记录；本轮未重新执行全 CI。
- 1.3：后续实现已补齐 `AppTheme.text(context)` fallback 与对应真实组件测试；保留历史未勾选状态，不伪造重新验收记录。
- 4.2：服务端内容版本缓存能力已由当前实现与主规格承载；原任务要求的完整暖缓存/回滚/私有策略回归未在本轮重跑，不补勾。
- 5.1：浏览器工具已接入多项具名 case，但 `compareBaseline` 与 `versionSwitchAndRollback` 未实现，真实业务字体参考构建对照与最终镜像版本切换未执行；不补勾。
- 5.2：最终镜像新旧同条件冷暖各至少 5 次、分阶段字节与 16 MiB 关口实测未执行；不补勾，不将规划数据当作实测结果。
