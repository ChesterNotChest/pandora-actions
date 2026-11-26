# standard--code-style Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 提交信息禁止署名尾注

#### Scenario: 无协作者尾注

- Test/check:
  - [X] githooks/commit-msg:38-44（源码人工复核，非自动化断言）：`grep -qiE 'co-authored-by|generated with|🤖'` 命中即置 `fail=1`
- Assertion scope: 含 `Co-Authored-By:` 的提交信息被钩子判定不合规。

#### Scenario: 无生成工具标记

- Test/check:
  - [X] githooks/commit-msg:38-44（源码人工复核，非自动化断言）：同一正则覆盖 `generated with` 与 `🤖` 图标
- Assertion scope: 生成工具文本与图标均被拒绝。

#### Scenario: 修正既有提交

- Test/check:
  - [ ] 覆盖缺口：无对仓库历史全部提交的扫描检查（钩子只在本地提交时生效，CI 无 commit message 回扫）
- Assertion scope: 历史提交合规性没有任何自动化证据。

### Requirement: 提交信息采用条目式格式

#### Scenario: 每行符合条目格式

- Test/check:
  - [X] githooks/commit-msg:56-67（源码人工复核，非自动化断言）：逐行匹配 `^- (NEW|AMEND|FIX) .+$`，跳过空行与 `#` 注释行，不合规即报行号
  - [X] githooks/commit-msg:68-88（源码人工复核，非自动化断言）：`fail` 非零时打印格式说明并 `exit 1`
- Assertion scope: 每行必须为"连字符+空格+大写关键字+空格+短句"。

#### Scenario: 关键字在允许集合内

- Test/check:
  - [X] githooks/commit-msg:46-54（源码人工复核，非自动化断言）：注释记录曾用 `^- [A-Z]+ .+$` 导致拼写错误放行，现收紧为白名单
  - [X] githooks/commit-msg:62（源码人工复核，非自动化断言）：正则枚举 `NEW|AMEND|FIX`，自造关键字被拒
- Assertion scope: 集合外关键字（含拼写错误）无法提交。

#### Scenario: 每条自足可读

- Test/check:
  - [ ] 覆盖缺口：属语义判断，钩子只校验形状（`commit-msg:62`），无任何检查断言条目内容可独立理解
- Assertion scope: 无可执行证据，仅格式约束。

#### Scenario: 不出现无信息量的条目

- Test/check:
  - [ ] 覆盖缺口：无对"更新了若干文件/修复了若干问题"类空条目的检测；`githooks/commit-msg` 无对应规则（对比 PR 正文侧才有占位判定 `scripts/ci/check_pr.py:173-205`）
- Assertion scope: 提交信息侧无空条目检查。

#### Scenario: 技术名词保留原文

- Test/check:
  - [ ] 覆盖缺口：无检查比对条目中的标识符是否与源码同名，无可执行证据
- Assertion scope: 语义要求，无自动化校验。

### Requirement: 规范由入库的钩子执行

#### Scenario: 钩子在仓库内

- Test/check:
  - [X] githooks/commit-msg 与 githooks/pre-commit（源码人工复核，非自动化断言）：两个钩子以仓库内文件形式存在
  - [X] githooks/commit-msg:10-12（源码人工复核，非自动化断言）：注释说明 `core.hooksPath githooks` 后 `.git/hooks/` 不再被读，故必须入库
- Assertion scope: 钩子随仓库分发，不依赖本地副本。

#### Scenario: 启用方式

- Test/check:
  - [X] githooks/commit-msg:6-9（源码人工复核，非自动化断言）：`git config core.hooksPath githooks`，一次配置即可
  - [X] githooks/pre-commit:6-8（源码人工复核，非自动化断言）：同一启用方式说明
- Assertion scope: 无需拷贝文件，一次配置指向仓库内目录。

#### Scenario: 不合规的提交被拒

- Test/check:
  - [X] githooks/commit-msg:69-88（源码人工复核，非自动化断言）：`fail != 0` 时 `exit 1`，git 侧不产生提交
  - [X] githooks/commit-msg:36-44 与 :62（源码人工复核，非自动化断言）：署名尾注与格式/关键字两类违规均置 `fail=1`，不区分放行
- Assertion scope: 三类违规共用同一失败出口，非仅提示后放行。

#### Scenario: 合并提交不受阻

- Test/check:
  - [X] githooks/commit-msg:30-34（源码人工复核，非自动化断言）：检测到 `$(git rev-parse --git-dir)/MERGE_HEAD` 时 `exit 0`
- Assertion scope: 合并流程的信息由 git 生成，钩子直接放行。

### Requirement: 脚本以 LF 检出并带执行位

#### Scenario: 脚本的执行位正确

- Test/check:
  - [ ] 覆盖缺口（源码人工复核，非自动化断言）：仓库内无任何检查枚举 `.sh` 与 `githooks/*` 的 `git ls-files -s` 模式是否为 `100755`；仅在 githooks/commit-msg:14-20 与 githooks/pre-commit:13-19 以注释记录人工核对方式
- Assertion scope: 要求仍靠人读注释执行，无门禁。

#### Scenario: 钩子的换行符正确

- Test/check:
  - [X] .gitattributes:17-21（源码人工复核，非自动化断言）：单独为无扩展名的钩子补 `githooks/*  text eol=lf`
  - [X] .gitattributes:14（源码人工复核，非自动化断言）：`*.sh text eol=lf` 覆盖 shell 脚本（不覆盖钩子）
- Assertion scope: 钩子按 LF 检出，不依赖 `*.sh` 规则。

#### Scenario: 换行符不符时的症状可辨认

- Test/check:
  - [X] .gitattributes:4-7 与 :17-20（源码人工复核，非自动化断言）：注释固定记录 `bad interpreter: No such file or directory` 症状与定位方向
  - [ ] 覆盖缺口：无检查实际执行一次 CRLF 脚本以确认症状，属文档性证据
- Assertion scope: 症状已写明，未自动化复现。

### Requirement: 后端业务规格按表拆分

#### Scenario: 实体表各自一份

- Test/check:
  - [X] openspec/specs/backend--user/spec.md、openspec/specs/backend--department/spec.md、openspec/specs/backend--team/spec.md（源码人工复核，非自动化断言）：三张表各一份独立 capability 目录（核对方式：列举 `openspec/specs/backend--*`）
  - [X] scripts/ci/run_checks.py:61-63（源码人工复核，非自动化断言）：`specs` 检查执行 `openspec validate --all --strict`，结构不合规即失败
- Assertion scope: 目录粒度可枚举核对，合并表规格会体现为缺少对应目录。

#### Scenario: 关联表独立

- Test/check:
  - [X] openspec/specs/backend--task-user/spec.md、openspec/specs/backend--user-department/spec.md、openspec/specs/backend--user-team/spec.md（源码人工复核，非自动化断言）：三张关系表各有独立规格
- Assertion scope: 每张关系表对应一个 `backend--` capability。

#### Scenario: 权限矩阵有表规格归属

- Test/check:
  - [X] openspec/specs/backend--role-permission/spec.md（源码人工复核，非自动化断言）：职位—权限实体关系表规格存在（30.87 KB），矩阵规则随该表承载
  - [X] pandora_server/src/resources/db/migration/V2__role_permissions.sql（源码人工复核，非自动化断言）：表结构为职位—权限关系行，矩阵格对应行记录
- Assertion scope: 无独立矩阵表或第二份规则文件。

#### Scenario: 表模块承载生成流程

- Test/check:
  - [X] openspec/specs/backend--ai-report/spec.md（源码人工复核，非自动化断言）：AI 报告模块的触发/生成/失败规则归入该表规格
  - [X] pandora_server/src/com/pandora/server/repositories/AIReportRepository.java 与 pandora_server/src/com/pandora/server/repositories/AIReportAttemptRepository.java（源码人工复核，非自动化断言）：生成流程对应 ai_report / ai_report_attempt 两张表，未拆为按逻辑分立的规格
- Assertion scope: 逻辑段落在表规格内，日志模块以输入输出衔接。

### Requirement: 前端业务规格按页面拆分

#### Scenario: 不同页面分别记录

- Test/check:
  - [X] openspec/specs/frontend--admin-personnel/spec.md 与 openspec/specs/frontend--field-ai/spec.md（源码人工复核，非自动化断言）：人员管理页与 AI 分析页各一份页面规格
- Assertion scope: 页面与规格一一对应，无合并页面规格。

#### Scenario: 页面访问多张表

- Test/check:
  - [X] openspec/specs/frontend--admin-organization/spec.md（源码人工复核，非自动化断言）：一张组织架构页面规格，后端分别引用各表规格
  - [ ] 覆盖缺口：无检查断言该页面规格的引用关系覆盖 user/department/team 三张表规格（只能人工比对）
- Assertion scope: 页面仍单份；跨表引用完整性未自动校验。

### Requirement: 业务规格迁移遵循分工边界

#### Scenario: 非业务规格保留

- Test/check:
  - [X] openspec/specs/ 下 `standard--backend-transport-security/spec.md`、`standard--self-contained-build/spec.md`、`standard--code-style/spec.md` 等非业务规格未被按表/页面重组（核对方式（源码人工复核，非自动化断言）：列举 `openspec/specs/standard--*`）
- Assertion scope: 非业务规格目录名与粒度保持不变。

#### Scenario: 旧规格仍有未迁移表

- Test/check:
  - [X] openspec/specs/backend--task/spec.md 与 openspec/specs/backend--admin-audit-log/spec.md（源码人工复核，非自动化断言）：任务与日志表仍有独立规格内容，未被从综合规格中移除
- Assertion scope: 部分迁出时未迁移表条款保留。

#### Scenario: 完全迁出的旧规格删除

- Test/check:
  - [X] openspec/changes/archive/（源码人工复核，非自动化断言）：历史归档目录保留原变更记录（核对方式：列举 `openspec/changes/archive/*`）
  - [ ] 覆盖缺口：无检查断言"旧主规格已删除而归档仍保留"，只能人工核对 `openspec/specs` 与 `openspec/changes/archive` 的对应关系
- Assertion scope: 归档未被追改；删除动作本身无门禁。

#### Scenario: 前端未纳入本批迁移

- Test/check:
  - [ ] 覆盖缺口：无检查比对"迁移分工清单"与已迁移页面集合；`openspec/specs/frontend--*` 的存在只能说明当前状态，不能证明按批次推进
- Assertion scope: 批次边界属流程约定，仓库内无对应校验。

### Requirement: 后端领域目录与业务规格一一对应

#### Scenario: 一个业务目录只有一个规格归属

- Test/check:
  - [ ] openspec/changes/refactor-service-a-identity/test-plan.md#Agent 完成检查
  - [ ] openspec/changes/refactor-service-b-organization/test-plan.md#Agent 完成检查
  - [ ] openspec/changes/refactor-service-c-task/test-plan.md#Agent 完成检查
  - [ ] openspec/changes/refactor-service-d-notification-audit/test-plan.md#Agent 完成检查
  - [ ] openspec/changes/refactor-service-e-journal-report/test-plan.md#Agent 完成检查
- Assertion scope: 五份迁移表与权威命名表一致，Task/TaskUser等目录分别只有一个主SPEC。
- Coverage note: 目录迁移尚未实施；由Agent按逐文件表执行并检查，使用现有编译和业务回归，不增加针对SPEC文本或目录命名的检查器。

#### Scenario: 同规格按需提供三类目录

- Test/check:
  - [ ] openspec/changes/refactor-service-a-identity/test-plan.md#Agent 完成检查
  - [ ] openspec/changes/refactor-service-b-organization/test-plan.md#Agent 完成检查
  - [ ] openspec/changes/refactor-service-c-task/test-plan.md#Agent 完成检查
  - [ ] openspec/changes/refactor-service-d-notification-audit/test-plan.md#Agent 完成检查
  - [ ] openspec/changes/refactor-service-e-journal-report/test-plan.md#Agent 完成检查
- Assertion scope: 同SPEC前缀一致，只迁实际文件，不为缺省部分创建空目录或门面。
- Coverage note: 目录迁移尚未实施；由Agent按逐文件表执行并检查，使用现有编译和业务回归，不增加针对SPEC文本或目录命名的检查器。

#### Scenario: 仓储和测试归类保持原文件

- Test/check:
  - [ ] openspec/changes/refactor-service-a-identity/test-plan.md#Agent 完成检查
  - [ ] openspec/changes/refactor-service-b-organization/test-plan.md#Agent 完成检查
  - [ ] openspec/changes/refactor-service-c-task/test-plan.md#Agent 完成检查
  - [ ] openspec/changes/refactor-service-d-notification-audit/test-plan.md#Agent 完成检查
  - [ ] openspec/changes/refactor-service-e-journal-report/test-plan.md#Agent 完成检查
- Assertion scope: 原仓储SQL和事务、测试方法输入与断言保持，原测试被构建发现。
- Coverage note: 目录迁移尚未实施；由Agent按逐文件表执行并检查，使用现有编译和业务回归，不增加针对SPEC文本或目录命名的检查器。

#### Scenario: 公共内容不冒充业务目录

- Test/check:
  - [ ] openspec/changes/refactor-service-a-identity/test-plan.md#Agent 完成检查
  - [ ] openspec/changes/refactor-service-b-organization/test-plan.md#Agent 完成检查
  - [ ] openspec/changes/refactor-service-c-task/test-plan.md#Agent 完成检查
  - [ ] openspec/changes/refactor-service-d-notification-audit/test-plan.md#Agent 完成检查
  - [ ] openspec/changes/refactor-service-e-journal-report/test-plan.md#Agent 完成检查
- Assertion scope: 公共基础/窄事实、测试设施和跨领域套件落入shared/integration，无CommonModule等无业务规格的目录。
- Coverage note: 目录迁移尚未实施；由Agent按逐文件表执行并检查，使用现有编译和业务回归，不增加针对SPEC文本或目录命名的检查器。

#### Scenario: 跨域整文件有明确落点

- Test/check:
  - [ ] openspec/changes/refactor-service-a-identity/test-plan.md#Agent 完成检查
  - [ ] openspec/changes/refactor-service-b-organization/test-plan.md#Agent 完成检查
  - [ ] openspec/changes/refactor-service-c-task/test-plan.md#Agent 完成检查
  - [ ] openspec/changes/refactor-service-d-notification-audit/test-plan.md#Agent 完成检查
  - [ ] openspec/changes/refactor-service-e-journal-report/test-plan.md#Agent 完成检查
- Assertion scope: 每个现有文件有明确唯一去向；原跨域完整流程和Scenario映射保持，不因归类复制拆分。
- Coverage note: 目录迁移尚未实施；由Agent按逐文件表执行并检查，使用现有编译和业务回归，不增加针对SPEC文本或目录命名的检查器。
