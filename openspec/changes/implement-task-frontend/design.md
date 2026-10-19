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

- 不改后端接口、不加后端能力。公司十大任务配置的后端另议（`QUESTIONS.md` Q-107）。
- 不改任何 capability 的 Requirement。

## Decisions

### D1 客户端由契约生成，不在页面里手拼请求

`standard--backend-api-contract` 要求两端客户端由契约派生、不手写。因此本变更的第一步就是重新生成客户端；页面只调用生成物。在页面里直接拼 URL 会让契约退化成一份没人遵守的文档，且接口变更不再能被 CI 的契约检查拦住。

### D2 一页一规格，逐页对应

按 `standard--code-style` 的前端按页面拆分：一个页面一个实现文件组，对应一份 `frontend--` 规格，不合并页面也不共用「通用任务列表」这类中间抽象去承载两页的行为。

### D3 后端缺口以「明确暂缺」处理，不用假数据顶替

两处片段在答复前无法正确实现：

- **公司十大任务配置**（Q-107）：后端没有承载这份有序配置的规格与表，前端无从保存。
- **任务详情页的关联人**：已由 `backend--task-user` 实现（原 Q-86 已清退），前端按新契约接入即可。

这两处显示为暂不可用并写明原因。**不用空数组、示例数据或前端本地存储冒充已实现** —— 那会让「还没有」看起来像「已经有了」，而这类假象在联调时最难拆穿。

### D4 其余页面不因缺口而停摆

除上述两处片段外，页面其余部分照常实现：管理端任务页的增删改查、日历三级视图、主页公司任务区域、个人十大任务列表的呈现与详情页的状态展示，都不依赖缺失的模块。

### D5 每个页面自带测试，验证随该页面一起落地

`flutter analyze` 必须无错误；有可断言行为的页面（日历的月格行数上限与三级导航、主页的四宫格定高与点击进入详情、详情页「待审核不显示为进行中」）另外落 `flutter test`。测试与页面同批提交，不留到最后补。

## Risks / Trade-offs

- **[本机 Dart 工具链不可用：客户端无法生成，本变更在此环境无法开工]** —— 逐项实测（Dart 3.13.3 / Flutter 3.47.4；崩溃均为原生访问违例 `ExceptionCode=0xC0000005`）：
  - `dart run build_runner build`：AOT 路径在编译 `_fe_analyzer_shared/src/flow_analysis/flow_analysis.dart` 时崩溃，报 `Failed to compile build script`。
  - 加 `--force-jit`：builder 编译与 `swagger_dart_code_generator` **都成功**（日志出现 `swagger_dart_code_generator on 1 input: 1 output`），随后在 JIT 优化编译器处理 `package:analyzer/src/dart/ast/ast.dart` 时崩溃。build_runner 在所有 builder 结束后才落盘，因此**生成物一个字节也没写出**（`lib/core/api/generated/` 的修改时间仍是 2026-10-10）。
  - 加 `--force-jit --build-filter="lib/core/api/generated/**"`：崩溃更早，在 `Running build hooks…` 阶段 —— 该阶段会为全部 builder 生成钩子，`analyzer` 仍被拉进来，故过滤不能绕开它。
  - `flutter analyze`：分析服务器同样崩在 `package:_fe_analyzer_shared`。
  - `--dart-jit-vm-arg` 当不了逃生口：build_runner 把它转发给 `dart run`，而 `dart run` 只接受 `--observe` / `--enable-asserts` / `--verbosity`，`--optimization-counter-threshold=-1` 被拒（`Could not find an option`）。
  
  **能用的**：`dart --version`、最简脚本、`dart analyze`（批量模式，实测 `No issues found!`，退出码 0）、`flutter pub get --enforce-lockfile`。关键区别是**分析可以、编译不行**：本机能静态分析 Dart 代码，但编译不动 `analyzer` 这类重负载，因此跑不了 build_runner。
  
  → 结论：客户端生成只能在 Dart 工具链正常的机器上做。在此之前**不产出替代实现** —— 在页面里手写 API 层会违反 `standard--backend-api-contract`，且 CI 的契约检查会立刻发现（见下一条）。
- **[本分支的契约检查会红，直到生成物刷新]** —— `scripts/ci/check_contract.py` 依次做三件事：比对**两份**契约快照、跑 `scripts/generate-clients.sh`、再断言 `git diff --exit-code -- pandora_actions/lib/core/api/generated` 为空且无未跟踪生成物。后端变更已把两份快照同步为逐字节相同（各含六个任务端点），但 `lib/core/api/generated/` 仍是旧契约的产物，故第三步必然失败。这是环境阻塞的直接后果，**不是可以绕过的检查**；本变更的 1.1 完成前，该检查保持红是如实的状态。
- **[Windows 未启用开发者模式，插件软链不可用]** —— `flutter pub get` 报告 "Building with plugins requires symlink support"。→ 影响到需要插件的构建与运行；纯静态分析与组件级 `flutter test` 未必受影响，但需在可用机器上确认。
- **[两处后端缺口]** —— 见 D3。它们不是本变更的缺陷，而是上游未定；本变更因此**不可能做到「五个页面全部完整可交互」**，完成度应按 D3 的口径判定。
- **[共享页面片段的归属]** —— `frontend--field-home` 被拆到四个模块（公司目标、公司任务、个人关联任务、近期日志），本变更只负责「公司任务区域」；改这一页时会与其它模块的片段相邻，归属以规格中的分段为准。

## Migration Plan

无数据迁移。页面为新增，不替换既有功能；作为管理端 Web 产物与员工端 APK 的一部分随既有构建流程发布。
