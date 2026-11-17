# procedure--prototype-workflow Test Plan

Spec: [spec.md](spec.md)

<!-- 本规格是流程约束，检查手段分三类：仓库脚本检查（可自动化）、仓库既成事实（人工核对路径）、无自动化证据（缺口）。 -->

## Current Mapping

### Requirement: 规格与未决问题只存在于 master

#### Scenario: 未决问题位于 master

- Test/check:
  - [X] `QUESTIONS.md`：仓库根唯一台账，含分类一览表与 `#### Q-<变更>-<序号>` 条目正文
  - [X] `openspec/codearts/audit/verify.py` `load_questions`（:482-504，编号规则 :209）：解析台账编号与条目状态
  - [ ] 覆盖缺口：无脚本校验该文件只存在于 master、原型分支上不存在。
- Assertion scope: 当前工作树内台账存在且按编号可解析；分支归属未校验。

#### Scenario: 分支不含规格

- Test/check:
  - [X] `python scripts/ci/run_checks.py specs` → `scripts/ci/check_no_docs.py`：仓库禁止独立 `docs/` 目录，规格只能留在 openspec/
  - [ ] 覆盖缺口：CI 只在 master push 与 PR 上运行，无法证明原型分支不含 openspec 规格与台账。
- Assertion scope: 只约束当前检出内容的目录形态。

### Requirement: 未决问题只有一份

#### Scenario: proposal 中只有指针

- Test/check:
  - [X] `openspec/schemas/anvil/templates/proposal.md`：模板无问题栏目，提案只允许指向台账（人工核对）
  - [ ] 覆盖缺口：无脚本判定「proposal 只允许指针」，也无可与指针格式比对的成例。
- Assertion scope: 现状是「没有重复」，不是被强制。

#### Scenario: 新增问题只有一个落点

- Test/check:
  - [X] `openspec/codearts/audit/verify.py`（:815-817）：draft 引用的 pending 编号必须存在于账本，否则 FAIL `pending_question_unknown`
  - [ ] 覆盖缺口：无检查阻止在 design.md/proposal.md 重复登记问题正文。
- Assertion scope: 编号引用可回查台账；正文重复未查。

### Requirement: 每次需求修改后检查规格对齐并登记问题

#### Scenario: 明确结论同步关联规格

- Test/check:
  - [X] `python scripts/ci/run_checks.py specs` → `scripts/ci/run_checks.py`（:61-63）`openspec validate --all --strict`：规格结构、Requirement/Scenario 与依赖引用合法
  - [ ] 覆盖缺口：跨规格条款一致性无机械判据。
- Assertion scope: 只保证单份规格结构合法，不保证多规格同步。

#### Scenario: 未确认冲突进入唯一台账

- Test/check:
  - [X] `openspec/codearts/audit/verify.py`（:482-504、:2697-2699）：读取台账编号与一览合计，可观测登记面变化
  - [ ] 覆盖缺口：无脚本要求「发现冲突必须登记」，也不校验条目含涉及文件/条款/影响/状态字段。
- Assertion scope: 台账可被读取与统计，登记完整性靠人工。

#### Scenario: 无未决问题时如实记录

- Test/check:
  - [ ] 覆盖缺口：无检查区分「如实记录无对齐问题」与「新增空条目」；当前一览合计非零，也没有零状态判据。
- Assertion scope: 无自动证据。

### Requirement: 答复后条目从台账清除

#### Scenario: 答复后不留副本

- Test/check:
  - [ ] 覆盖缺口：无脚本校验答复后条目已从台账删除；台账内仍内嵌「采用默认」答复正文。
  - [ ] 覆盖缺口：`openspec/questions/archive/` 下保留已答复表格，是否属副本需人工确认。
- Assertion scope: 无自动证据，且现存在已答复正文。

#### Scenario: 台账回到空

- Test/check:
  - [ ] 覆盖缺口：无检查断言一览合计为 0；`verify.py` 只在匹配到合计行时取值。
- Assertion scope: 现状非零，无自动判据。

### Requirement: 合并方向单向

#### Scenario: 同步 master 的新内容

- Test/check:
  - [ ] 覆盖缺口：`scripts/` 与 `.github/` 内检索 prototype/worktree/rebase 均 0 命中，合并方向无自动检查。
- Assertion scope: 无自动证据。

#### Scenario: 原型不再需要时

- Test/check:
  - [ ] 覆盖缺口：无分支存在性/删除校验，也没有证明 master 不依赖该分支的检查。
- Assertion scope: 无自动证据。

### Requirement: 同步 master 只用 merge

#### Scenario: 同步方式

- Test/check:
  - [ ] 覆盖缺口：无 rebase 禁用判据。
- Assertion scope: 无自动证据。

### Requirement: 收割时使用 worktree

#### Scenario: 收割时的目录布局

- Test/check:
  - [ ] 覆盖缺口：全仓 `worktree` 只出现在本规格与其归档副本，无收割脚本或可复核样例。
- Assertion scope: 无自动证据。

### Requirement: 不审不查的豁免不越过原型

#### Scenario: 原型代码需要保留时

- Test/check:
  - [X] `openspec/schemas/anvil/schema.yaml`（:13-15、:301-306）：评审门与 test-plan 映射属 agent 指令而非机械门禁；PR 侧只有 `scripts/ci/check_pr.py` 校验正文 NEW/FIX 栏目
  - [ ] 覆盖缺口：无「原型代码不得直接进 master」的来源/分支判定。
- Assertion scope: 只有正文与计划层面的形式检查。

### Requirement: 豁免有期限

#### Scenario: 上手使用之后

- Test/check:
  - [ ] 覆盖缺口：无脚本追踪原型分支是否已删除或已重写并审查。
- Assertion scope: 无自动证据。

### Requirement: 分支随未决问题的清零而结束

#### Scenario: 未决问题全部答复

- Test/check:
  - [ ] 覆盖缺口：无「未答复为 0 则删除分支」的判据；`verify.py`（:492-501）只标注条目状态。
- Assertion scope: 无自动证据。

#### Scenario: 清零的认定

- Test/check:
  - [ ] 覆盖缺口：需求方认定无法在仓库中表达或校验，无确认记录载体。
- Assertion scope: 无自动证据。

### Requirement: 原型按正式内容构建，置于独立分支

#### Scenario: 原型与正式内容同构

- Test/check:
  - [ ] 覆盖缺口：仓库内无原型分支可检视；无检查比较原型与 master 的构建入口。
- Assertion scope: 无自动证据。

#### Scenario: 隔离靠分支

- Test/check:
  - [ ] 覆盖缺口：无检查禁止另建工程/目录（`check_no_docs.py` 只禁 `docs/`）。
- Assertion scope: 无自动证据。

### Requirement: 原型连接真实后端

#### Scenario: 数据来自真实后端

- Test/check:
  - [ ] 覆盖缺口：无假数据/本地模拟数据扫描；相邻证据只要求契约由真实服务端导出（`scripts/ci/check_contract.py:65-99`）。
- Assertion scope: 无自动证据。

### Requirement: 员工端原型产出可安装的 APK

#### Scenario: 员工端可上手

- Test/check:
  - [X] `python scripts/build-field-apk.py`（:72-96）：构建 `app-release.apk` 并以 `scripts/ci/check_android_plugin_registrant.py`（:127-160）校验 dex 中的插件注册
  - [ ] 覆盖缺口：未在任何设备/模拟器安装运行，可安装性只有产物与 dex 内容证据。
- Assertion scope: APK 产出成功且 dex 含插件注册与 image_picker 通道。

#### Scenario: APK 的构建位置

- Test/check:
  - [X] `scripts/build-field-apk.py`（:1-19、:51-57）：APK 的唯一入库构建入口
  - [X] `.github/workflows/ci.yml`（:83-85）：流水线只有 frontend/frontend-build/frontend-android-plugin，无 APK 构建步骤
- Assertion scope: APK 构建责任留在本机，流水线无该步骤。

#### Scenario: 流水线里员工端只构建 Web 形态

- Test/check:
  - [X] `.github/workflows/ci.yml`（:83-85）+ `scripts/ci/run_checks.py`（:84-94）：Web 形态经 `scripts/build-admin-web.sh` 构建，android 只做注册表检查
  - [ ] 覆盖缺口：无「不得新增 Android SDK/构建阶段」的守卫。
- Assertion scope: 当前步骤清单不含 APK 构建与 SDK 安装。

#### Scenario: APK 构建命令不含 Web 专用参数

- Test/check:
  - [X] `scripts/build-field-apk.py`（:72-81）：参数为 `--release --no-pub -t lib/main_field.dart --android-project-arg=kotlin.incremental=false`
  - [X] `scripts/build-admin-web.sh`（:85-88、:98-102）：`--no-web-resources-cdn` 只出现在 Web 构建并校验 `useLocalCanvasKit`
- Assertion scope: Web 专用开关未施加到 APK 命令。

#### Scenario: 未在设备上验证时如实标记

- Test/check:
  - [ ] 覆盖缺口：无验收记录模板或脚本要求「已产出、未在设备上验证」字样。
- Assertion scope: 无自动证据。

#### Scenario: 缺少设备不阻塞交付

- Test/check:
  - [X] `scripts/build-field-apk.py`（:88-101）：APK 存在即打印 SIZE/SHA256 并返回 0，构建链无设备/adb 步骤
  - [ ] 覆盖缺口：记录格式无校验。
- Assertion scope: 缺设备不影响构建成功。

### Requirement: 原型的校验以入库脚本为入口

#### Scenario: 本地与流水线同一入口

- Test/check:
  - [X] `scripts/ci/run_checks.py`（:58-96）：单一入口覆盖 specs/infrastructure/backend/frontend/frontend-build/frontend-android-plugin/contract
  - [X] `.github/workflows/ci.yml`（:36-37、:83-85、:116）：流水线调用的正是同一批子命令
- Assertion scope: 两侧入口与判据是同一份代码。

#### Scenario: 不以人工比对为唯一手段

- Test/check:
  - [X] `python scripts/ci/run_checks.py contract` → `scripts/ci/check_contract.py`（:49-52、:119-134）：契约漂移与生成客户端滞后由脚本判定
- Assertion scope: 契约与生成客户端一致性有可复核结论。

#### Scenario: 原型分支不另立判据

- Test/check:
  - [X] `scripts/ci/*.py` 与 `run_checks.py`（:58）的 check 集合是唯一判据清单
  - [ ] 覆盖缺口：无检查阻止原型分支另写脚本，也无原型分支可核对复用情况。
- Assertion scope: master 侧入口唯一，分支侧无守卫。

### Requirement: 原型覆盖全部能力，不构建旁路

#### Scenario: 覆盖全部能力

- Test/check:
  - [ ] 覆盖缺口：无「原型覆盖全部能力」的清单比对或覆盖率检查。
- Assertion scope: 无自动证据。

#### Scenario: 阻塞时不绕行

- Test/check:
  - [ ] 覆盖缺口：无假数据/模拟逻辑扫描，与「数据来自真实后端」为同一缺口。
- Assertion scope: 无自动证据。

### Requirement: goal 的描述优先于本规格

#### Scenario: goal 放宽了标准

- Test/check:
  - [ ] 覆盖缺口：仓库无 goal 声明产物，也无冲突时以 goal 为准的核对脚本。
- Assertion scope: 无自动证据。

#### Scenario: goal 未额外声明

- Test/check:
  - [ ] 覆盖缺口：无检查确认未声明时回落到本规格。
- Assertion scope: 无自动证据。

### Requirement: 不可读的约束源不作为判断依据

#### Scenario: 遇到不可读的约束源

- Test/check:
  - [ ] 覆盖缺口：无约束源清单或可读性检查。
- Assertion scope: 无自动证据。

## 缺口汇总

- 分支与 git 操作类（合并方向单向、只用 merge、worktree 收割、豁免期限、清零结束分支、隔离靠分支、分支不含规格）：仓库无任何 prototype/worktree/rebase/分支存在性判据，全部人工核对。
- 台账类（答复后清除、回到空、只看一份）：`verify.py` 只做编号解析与引用回查，无「答复即删除」「合计为 0」「正文不得重复」的断言。
- 需求方认定类（清零认定、未在设备上验证的标记、记录格式）：无验收记录载体。
- 质量面类（覆盖全部能力、不绕行假数据、真实后端数据、goal 优先、不可读约束源）：无扫描器或清单。
- 已有自动证据：APK 本地构建与 dex 校验、流水线无 APK/无 Android SDK、Web 专用参数隔离、入库脚本单一入口、契约与生成客户端漂移。
