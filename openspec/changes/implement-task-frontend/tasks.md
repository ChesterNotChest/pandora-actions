# Tasks

**执行前置条件**：Dart / Flutter 工具链必须可用。本机实测不可用（`dart run build_runner build` 与 `flutter analyze` 均原生崩溃，见 [design.md](design.md) 的风险一节），因此本变更**尚未开工**；在工具链不可用的机器上动手会产出无法 `analyze` 的代码，比不动手更糟。

验证命令说明：`flutter analyze` 须无错误；`flutter test` 须全绿。这两个命令会写入工作区外的 pub 缓存与 SDK 目录，在受限沙箱下需要更宽的权限。

## 1. 客户端生成（一切的前置）

- [ ] 1.1 运行 `scripts/generate-clients.sh`，从已提交的契约重新生成两端客户端。验证：`pandora_actions/openapi/openapi.json` 与 `pandora_server/openapi.json` 内容一致（**已由后端变更同步为逐字节相同**）；`lib/core/api/generated/` 中出现六个任务端点对应的方法；生成物与脚本产出逐字节一致（无手工修改）。
- [ ] 1.2 确认生成物被纳入版本控制、且页面只经由它访问接口。验证：全仓检索不到页面内手拼的 `/api/tasks` 字面量。

## 2. 管理端任务页（`frontend--admin-task`）

- [ ] 2.1 任务列表：分页读取、按状态过滤，显示名称、状态、来源与截止时间。验证：`flutter test` 覆盖分页末页判据与状态过滤；同一用户在管理端与员工端创建的任务来源判定一致。
- [ ] 2.2 新增、编辑与逻辑删除任务。验证：删除后列表不再出现该任务，而按标识仍能读到它（逻辑删除，不是物理移除）。
- [ ] 2.3 任务的审核与终止入口按后端合同显示。验证：无审核资格者看不到审核入口、非创建者看不到终止入口；即使绕过前端直接调用，后端仍按合同拒绝（后端行为已由归档变更的测试覆盖）。
- [ ] 2.4 公司十大任务配置片段：**依赖 `QUESTIONS.md` Q-83 的答复**。验证：答复前该片段显示明确的暂缺说明，且不向任何存储写入 —— 不用本地存储或空数据冒充已实现。

## 3. 个人十大任务列表（`frontend--field-personal-top-tasks` 的列表呈现）

- [ ] 3.1 列表呈现本人有效关联任务，标题可进入完整详情页。验证：`flutter test` 断言列表数据源为本人关联任务，且不与日志面同时驻留（翻转的另一面）。
  - 手选与展示顺序属 `backend--task-user` 的模块，不在本变更内；本变更只做呈现与进入详情。

## 4. 任务详情页（`frontend--field-task-detail`）

- [ ] 4.1 呈现名称、进度、详情、截止时间；进度直接显示真实四状态，不换算百分比；不出现优先级与紧急程度。验证：`flutter test` 断言待审核任务的详情不被显示为进行中，且页面上不存在百分比进度。
- [ ] 4.2 关联人片段：**依赖 `QUESTIONS.md` Q-86 的答复**。验证：答复前显示明确的暂缺说明，不用空数组冒充「没有关联人」。
- [ ] 4.3 三个入口（主页任务项、日历周与日视图的任务项、个人十大任务的标题）进入的是同一份详情内容。验证：`flutter test` 对同一任务经三个入口断言相同的可见属性。

## 5. 员工端日历视图（`frontend--field-calendar`）

- [ ] 5.1 默认进入月视图；月格最多三个任务行，多出以下方省略号提示。验证：`flutter test` 断言单格任务行数上限与省略号提示。
- [ ] 5.2 周视图按周一开始、日视图按日期筛选并覆盖该日完整任务；三级视图可逐级返回。验证：`flutter test` 断言三级导航与返回。
- [ ] 5.3 年月选择面板**确认后**才生效；「回到本月」按需出现。验证：`flutter test` 断言未确认时不改变当前视图。
- [ ] 5.4 加载中与失败时月视图保持整月平铺。验证：`flutter test` 覆盖失败态仍渲染完整月格。

## 6. 主页公司任务区域（`frontend--field-home`）

- [ ] 6.1 只读呈现公司任务，点击任务项进入完整详情。验证：`flutter test` 断言点击后进入详情路由，且主页内不可编辑。
- [ ] 6.2 四宫格在任何状态下严格保持两行两列、等大定高，内容多不撑高所在格。验证：`flutter test` 用超长内容断言格子高度不变。
  - 本变更只负责「公司任务」这一格；公司目标、个人关联任务与近期日志三格分属其它模块。

## 7. 收尾

- [ ] 7.1 全量验证：`flutter analyze` 无错误；`flutter test` 全绿；`dart format` 无差异。
- [ ] 7.2 实现中若发现页面合同本身有缺口，登记根目录 `QUESTIONS.md` 并更新一览表计数。验证：计数与条目数一致。
- [ ] 7.3 按 `standard--code-style` 的条目式格式提交到 `feat-task`，不提交 `master`。验证：每条信息通过仓库自带的 `githooks/commit-msg`（退出码 0），且 `git branch --contains HEAD` 不含 `master`。
- [ ] 7.4 归档本变更。验证：`openspec archive implement-task-frontend --skip-specs` 成功，工件移入 `openspec/changes/archive/`。

## 阻塞记录

- **1.1 及其后全部任务都卡在同一个环境阻塞上**：本机 Dart 工具链能分析、不能编译。`dart analyze` 通过（实测 `No issues found!`），而 `dart run build_runner build` 在 AOT、`--force-jit`、`--build-filter` 三种模式下分别崩在 `_fe_analyzer_shared` 编译、`package:analyzer` 的 JIT 优化编译与 `Running build hooks…` 阶段（原生访问违例 `0xC0000005`）。逐项复现命令与日志位置见 [design.md](design.md) 的风险一节。
- **本分支的契约检查会红，直到 1.1 完成**：`scripts/ci/check_contract.py` 断言生成物与契约一致。两份契约快照已由后端变更同步为逐字节相同，但 `lib/core/api/generated/` 仍是旧契约的产物，故该检查必然失败。这是如实状态，不绕过它。
- 2.4 与 4.2 另有上游依赖：`QUESTIONS.md` Q-83（公司十大任务配置的后端规格）与 Q-86（任务详情页的关联人）答复前无法完成。因此本变更的完成度上限是「除这两处片段外全部可用」。
- 已核实与阻塞无关的项：`run_checks.py specs` 49 项全过、`run_checks.py infrastructure` 48 项全过 —— 说明后端的规格与工件本身没有问题。
