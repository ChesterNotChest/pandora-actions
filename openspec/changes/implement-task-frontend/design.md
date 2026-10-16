# Design

## Context

见 [proposal.md](proposal.md) 的 Why。落地前必须知道的现状：

- 后端的任务模块已归档（`openspec/changes/archive/2026-10-16-implement-task-module/`）：六个端点，契约提交在 `pandora_server/openapi.json`。
- 生成链路是既有的、不由本变更发明：`pandora_server/openapi.json` → `scripts/generate-clients.sh` → 复制到 `pandora_actions/openapi/openapi.json` → `dart run build_runner build`（swagger_dart_code_generator）→ `lib/core/api/generated/`。
- Flutter 工程当前只有两个入口（`main_admin.dart`、`main_field.dart`）与三张页面（`admin_home_page`、`admin_system_page`、`field_home_page`），路由表分别在 `lib/admin/admin_app.dart` 与 `lib/field/field_app.dart`。
- `backend--task-user`（关联表）与「公司十大任务」的独立有序配置**都没有后端**。

## Goals / Non-Goals

**Goals**

- 五个页面按各自规格可用，且都经由生成的客户端访问接口。
- 页面对后端缺口的处理方式**可被评审一眼看出**：明确的暂缺说明，而不是看起来正常但没有数据的界面。

**Non-Goals**

- 不改后端接口、不加后端能力。公司十大任务配置的后端另议（`QUESTIONS.md` Q-83）。
- 不改任何 capability 的 Requirement。

## Decisions

### D1 客户端由契约生成，不在页面里手拼请求

`standard--backend-api-contract` 要求两端客户端由契约派生、不手写。因此本变更的第一步就是重新生成客户端；页面只调用生成物。在页面里直接拼 URL 会让契约退化成一份没人遵守的文档，且接口变更不再能被 CI 的契约检查拦住。

### D2 一页一规格，逐页对应

按 `standard--code-style` 的前端按页面拆分：一个页面一个实现文件组，对应一份 `frontend--` 规格，不合并页面也不共用「通用任务列表」这类中间抽象去承载两页的行为。

### D3 后端缺口以「明确暂缺」处理，不用假数据顶替

两处片段在答复前无法正确实现：

- **公司十大任务配置**（Q-83）：后端没有承载这份有序配置的规格与表，前端无从保存。
- **任务详情页的关联人**（Q-86）：关联表属 `backend--task-user`，接口尚无该字段。

这两处显示为暂不可用并写明原因。**不用空数组、示例数据或前端本地存储冒充已实现** —— 那会让「还没有」看起来像「已经有了」，而这类假象在联调时最难拆穿。

### D4 其余页面不因缺口而停摆

除上述两处片段外，页面其余部分照常实现：管理端任务页的增删改查、日历三级视图、主页公司任务区域、个人十大任务列表的呈现与详情页的状态展示，都不依赖缺失的模块。

### D5 每个页面自带测试，验证随该页面一起落地

`flutter analyze` 必须无错误；有可断言行为的页面（日历的月格行数上限与三级导航、主页的四宫格定高与点击进入详情、详情页「待审核不显示为进行中」）另外落 `flutter test`。测试与页面同批提交，不留到最后补。

## Risks / Trade-offs

- **[本机 Dart 工具链不可用，本变更无法在此环境执行或验证]** —— 实测 Dart 3.13.3：`dart run build_runner build` 与 `flutter analyze` 均以原生访问违例崩溃（`ExceptionCode=0xC0000005`），pub 预编译随后报 `PathNotFoundException`（临时快照文件未生成导致改名失败）；而 `dart --version` 与一个最简脚本可以正常执行，说明不是 Dart 缺失、也不是本项目代码的问题。`flutter pub get --enforce-lockfile` 反而成功。→ 本变更在工具链可用的机器上执行；**在工具链不可用时宁可不动手，也不产出无法 `analyze` 的 Dart 代码**。该阻塞已记录在归档变更的 design 风险一节。
- **[Windows 未启用开发者模式，插件软链不可用]** —— `flutter pub get` 报告 "Building with plugins requires symlink support"。→ 影响到需要插件的构建与运行；纯静态分析与组件级 `flutter test` 未必受影响，但需在可用机器上确认。
- **[两处后端缺口]** —— 见 D3。它们不是本变更的缺陷，而是上游未定；本变更因此**不可能做到「五个页面全部完整可交互」**，完成度应按 D3 的口径判定。
- **[共享页面片段的归属]** —— `frontend--field-home` 被拆到四个模块（公司目标、公司任务、个人关联任务、近期日志），本变更只负责「公司任务区域」；改这一页时会与其它模块的片段相邻，归属以规格中的分段为准。

## Migration Plan

无数据迁移。页面为新增，不替换既有功能；作为管理端 Web 产物与员工端 APK 的一部分随既有构建流程发布。
