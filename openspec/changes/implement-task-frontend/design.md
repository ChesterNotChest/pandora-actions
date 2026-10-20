# Design

## 当前实施指针（2026-10-19）

页面与真实 API 装配的当前证据见 `../archive/2026-10-20-implement-frontend-specs/api-integration.md` 和 `../archive/2026-10-20-implement-frontend-specs/verification.md`。Q-115 服务端 keyword／日期交集过滤已实现；内容与关联人按 dev 已确认合同分阶段提交；Q-107 公司十大任务手选配置已按用户确认退役，右上改读 dev 的 `GET /api/tasks/assigned/upcoming-home`，不再提供管理员配置。Q-117 清空语义以根 `QUESTIONS.md` 当前记录为准。下列起草时的上下文和工具链故障作为历史背景保留，不再作为当前阻塞依据。

## Context（起草背景）

见 [proposal.md](proposal.md) 的 Why。落地前必须知道的现状：

- 后端的任务模块已归档（`openspec/changes/archive/2026-10-16-implement-task-module/`）：六个端点，契约提交在 `pandora_server/openapi.json`。
- 生成链路是既有的、不由本变更发明：`pandora_server/openapi.json` → `scripts/generate-clients.sh` → 复制到 `pandora_actions/openapi/openapi.json` → `dart run build_runner build`（swagger_dart_code_generator）→ `lib/core/api/generated/`。
- Flutter 工程当前只有两个入口（`main_admin.dart`、`main_field.dart`）与三张页面（`admin_home_page`、`admin_system_page`、`field_home_page`），路由表分别在 `lib/admin/admin_app.dart` 与 `lib/field/field_app.dart`。
- `backend--task-user`（关联表）已具备；「公司十大任务」的独立有序配置在起草时被误认为后端缺口，后按 Q-107 退役，当前右上自动读取同一模块的 upcoming-home，V24 历史迁移原样保留、不再作为当前实现。

## Goals / Non-Goals

**Goals**

- 五个页面按各自规格可用，且都经由生成的客户端访问接口。
- 页面对后端缺口的处理方式**可被评审一眼看出**：明确的暂缺说明，而不是看起来正常但没有数据的界面。

**Non-Goals**

- 页面变更不自行发明后端合同；公司十大任务手选配置已按 Q-107 退役，本变更不新增或恢复该配置入口。
- 不改任何 capability 的 Requirement。

## Decisions

### D1 客户端由契约生成，不在页面里手拼请求

`standard--backend-api-contract` 要求两端客户端由契约派生、不手写。因此本变更的第一步就是重新生成客户端；页面只调用生成物。在页面里直接拼 URL 会让契约退化成一份没人遵守的文档，且接口变更不再能被 CI 的契约检查拦住。

### D2 一页一规格，逐页对应

按 `standard--code-style` 的前端按页面拆分：一个页面一个实现文件组，对应一份 `frontend--` 规格，不合并页面也不共用「通用任务列表」这类中间抽象去承载两页的行为。

### D3 按当前真实合同接入

公司十大任务不再使用 GET／PUT `/api/tasks/company-top` 或候选端点；右上只读 `GET /api/tasks/assigned/upcoming-home`，由 `backend--task-user` 定义本人有效关联、查看权限、东八区今天或未来截止、截止时间／任务 id 排序和最多十条。管理端不提供独立配置，V24 `task_home`／`task_home_slot` 为历史迁移原样保留。关联人由 `backend--task-user` 承载。

### D4 列表过滤与分阶段编辑

任务与人员 keyword 搜索、任务 rangeStart／rangeEnd 日期交集筛选均在服务端分页前执行。编辑与重提只提交内容；关联人通过独立端点整组替换。同时变更时先保存内容，再保存关联人，第二阶段失败明确反馈部分保存；写入后姓名补全或刷新失败仍告知已保存。可选字段清空继续受 Q-117 边界约束。

### D5 每个页面自带测试，验证随该页面一起落地

`flutter analyze` 必须无错误；有可断言行为的页面（日历的月格行数上限与三级导航、主页的四宫格定高与点击进入详情、详情页「待审核不显示为进行中」）另外落 `flutter test`。测试与页面同批提交，不留到最后补。

## Risks / Trade-offs（起草时历史记录；当前不据此阻塞）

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
- **[起草时后端缺口，现按 dev 退役]** —— Q-107 公司任务手选配置已退役，不再作为待补接口；右上自动读取由 `backend--task-user` 的 upcoming-home 提供，关联人接口已具备。完整页面交互仍须单独验收，不能由接口存在推断通过。
- **[共享页面片段的归属]** —— `frontend--field-home` 被拆到四个模块（公司目标、公司任务、个人关联任务、近期日志），本变更只负责「公司任务区域」；改这一页时会与其它模块的片段相邻，归属以规格中的分段为准。

## Migration Plan

无前端数据迁移。管理端公司十大任务配置入口已退役；后端 V24 `task_home`／`task_home_slot` 历史迁移原样保留，不再被首页读取，也不回滚。页面为新增，不替换既有功能；作为管理端 Web 产物与员工端 APK 的一部分随既有构建流程发布。
