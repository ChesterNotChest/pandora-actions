# 下一阶段工作交接提示词

记录时间：2026-10-16。将以下内容复制到新 Work，或在新会话中要求先阅读本文件。分支、PR、CI 等状态可能变化，开始时必须重新核对。

---

请接手 `D:\Mine\code\thirdP\demo` 仓库下一阶段的工作。先阅读本交接和仓库实际文件，再根据我随后提供的具体任务操作；不要因为交接中提到历史操作就重复执行。

## 一、协作要求

- 使用中文沟通。需求不明确或存在业务冲突时，先集中向我提问，或整理 Markdown 供确认；不要自行决定未确认业务规则。
- 以当前已确认主规格和后续明确答复为依据，不凭空增加字段、类型、接口、业务要求或计算口径。
- 默认只在本地工作。除非我明确要求，不提交、不推送、不创建或合并 PR。本次会话的提交授权不自动延续为下一阶段的持续上传授权。
- 拉取并合并上游时，先保护本地修改；若有冲突，先说明差异并提出建议，达成一致后再解决。不能整体接受某一侧而丢失已确认规则。
- 不上传 `.agents/`、技能文件、`.codex/`、凭据或 `outputs/` 本地工具与产物。不随意删除未跟踪文件。
- 只修改当前任务范围内文件；区分文档规划、主规格同步、代码实现和远程发布。

## 二、当前 Git 和 PR 状态（启动时重新验证）

- 仓库：`git@github.com:ChesterNotChest/pandora-actions.git`。
- 本地与远程工作分支：`spec-hsxxV2.0`，注意不要混用旧的 `spec-hsxx` 或 `hsxx`。
- 最新已推送提交：`0cef888579e5bc51256873bb5fa85ea4cfc67e30`。
- 该提交是合并提交，父提交为本分支 `fc596bad8794544c846cd6313d111a04f22abd5e` 和 master `928b4793b737b1fb04af5777e16ef4e4f08fc153`。
- PR：[#8 完善部门团队组织规格、落实问题答复并同步 master](https://github.com/ChesterNotChest/pandora-actions/pull/8)。方向为 `spec-hsxxV2.0` → `master`。
- 上次远程核对：PR 已打开、无合并冲突，CI 仍在运行；没有执行合入 master。不要将这个快照当成当前 PR/CI 结果。
- 写本文件前工作区仅有未跟踪 `outputs/`；本交接文件是新增本地文档，尚未提交或上传。
- 本次 PR 覆盖本分支组织规则更新、今天两处补充及 master 同步合并。master 自带的技术迁移、展示更新不应重复声称为本分支新增交付。

## 三、最近确认的组织业务规则

1. 团队必须归属一个部门，部门包含团队；不能恢复为“部门与团队并列、团队不绑定部门”。
2. 用户—部门、用户—团队关系仍为多对多。团队负责人和成员在负责/加入团队期间，必须具备团队所在部门的用户—部门关系；相关写入和移除均校验一致性，不自动补建或删除部门关系替代校验。
3. 部门老总只能直接维护自己负责部门下的团队及负责人，不能直接维护普通团队成员。这里的管理仅指组织关系维护和负责人任命，不扩大人员资料、任务或审核权限。
4. 团队长维护自己负责团队的成员，不能创建团队、任命负责人或将团队改属。
5. 管理员和创始人保留全局组织维护能力，但任何角色都不能把已有团队改属其他部门。权限矩阵与组织业务边界须同时满足。
6. 团队长允许登录管理端；员工不允许。进入管理端不代表获得额外业务权限，其他认证和会话规则以当前主规格为准。
7. 今天下午补充一：已有无部门团队不做历史迁移或兼容设计，由编码阶段清洗数据库；目前没有实际执行数据库清洗。
8. 今天下午补充二：部门删除时，下属团队一并**逻辑删除**。保留记录和已有关系，不扩大为物理删除关系、删除用户、任务或日志。
9. 团队长与员工的一般任务增改使用创建者准则 `crt:edit:task`；任务审核是独立资格，不因可审核而获得一般编辑权限。
10. 优先级已移除，不应因任务重审条件或旧文档引用而恢复。

相关主规格优先阅读：

- `backend--department`、`backend--team`、`backend--user-department`、`backend--user-team`。
- `backend--role-permission`（权限矩阵的权威归属）、`backend--user`、`backend--task`。
- `frontend--admin-organization`、`frontend--admin-shell`。
- 答复归档：`openspec/changes/archive/2026-10-16-organization-question-decisions/decisions.md`。

## 四、master 合并时确认的处理原则

- 保留上面的本地最新组织业务决定，接收 master 的公共技术规格迁移、认证职责归属及其他已确认更新。
- 七份公共技术规格已由 `backend--*` 迁往 `standard--backend-*`：admin-web-hosting、api-contract、containerized-deployment、data-access、data-model-common、server-foundation、transport-security。
- 原 `backend--security` 已删除，认证职责并入 `backend--user`；密码散列相关合同也归用户规格。不要重新创建旧职责的重复规格。
- README、规格交叉引用、CodeArts manifest 及规格底部追溯信息要与最终规格保持一致，保留有效工作项 ID。本次本地追溯修改不代表远程 CodeArts 已更新。
- `front_change_summary.md` 在 master 中存在，已保留 master 版本。用户口头简称的 `front_change.md` 并非实际文件名。
- 本地删除的 `team_work_allocation.md` 和临时 `master_merge_review.md` 最终没有随提交恢复；不要凭旧会话链接重新创建。
- 曾尝试合并 dev，但用户随后要求回退，已执行回退；本次实际提交的是 master 合并，不是直接继续旧 dev 合并。不要重复执行 `outputs/` 中旧的合并脚本，它们写死了历史提交和快照。

## 五、需求台账与 OpenSpec 工作方式

- 先读 `openspec/README.md`、`openspec/specs/procedure--spec-naming/spec.md`、`openspec/specs/procedure--prototype-workflow/spec.md`，以及目标规格和依赖。
- 后端业务按一张表一份 spec，前端业务按一个页面一份 spec；其他标准和流程保持各自归属，以规则文件为准。
- 每次新增、修改、删除需求或吸收答复后，检查相关 Purpose、Scope（若有）、要求、场景、权限、依赖引用是否一致。
- 未决问题只在根目录 `QUESTIONS.md` 记录正文，其他文件只放指针。写明文件条款、冲突或缺口、待确认问题、影响和状态，并更新计数。
- 答复确认后同步所有关联规格，清退问题；必要决定按仓库已有形式归档。不要在问题台账重复保存已解决结论。
- 当前台账合计为 0。Q-73～Q-77 已落实并归档，合并过程中的 Q-78、Q-79 已清退；编号不复用，新问题至少从 Q-80 起，并先核对是否已有更高编号。
- 规格未实现不等于任务已经完成。不要仅因同步主规格就自动勾完编码任务或归档变更。

本地技能位于 `.agents/skills/`。使用前读取对应 `SKILL.md`：

| 意图 | 技能 |
|---|---|
| 分析需求、确认影响和问题 | `$openspec-explore` |
| 创建新的变更方案和配套文档 | `$openspec-propose` |
| 修改现有变更规划文档 | `$openspec-update-change` |
| 将已确认 delta 同步主规格 | `$openspec-sync-specs`（新会话可先检查是否仍安装；本次本地技能目录枚举中未出现） |
| 实现变更中的任务 | `$openspec-apply-change` |
| 完成后归档 | `$openspec-archive-change` |

技能是否可用以新会话的技能列表和实际文件为准，不凭本表认定已经安装。

## 六、避免旧结论覆盖当前规格

本项目经历过多轮上游对齐，不能只凭早期聊天恢复规则。例如两状态任务、职称/晋升、主页完全禁止详情、取消日志 @任务等早期表述已有后续调整。下一阶段涉及这些内容时，先读当前主规格及关联归档；本交接没有列出的业务细节不代表需要重新发明或恢复旧方案。

## 七、校验与提交规范

- 上次合并结果已验证：`openspec.cmd validate --specs`，48 份通过、0 失败；`mvn.cmd -B -o -f pandora_server/pom.xml test`，8 项通过、0 失败、0 错误；Git 差异空白检查通过、无未解决冲突。
- 这些结果只覆盖当时的提交，不代表新修改已验证，不代表所有端到端业务实现已通过。
- 提交规则见 `standard--code-style`：条目式 `- NEW 中文短句`、`- AMEND 中文短句`、`- FIX 中文短句`；不附工具署名或 Co-Authored-By。
- PR 规则见 `standard--pull-request-format` 与 `.github/pull_request_template.md`：使用 `NEW | 新增内容`、`FIX | 修复漏洞`，至少一个栏目有真实交付条目；验证说明可选。PR 按相对于目标分支的实际差异描述。
- Windows Git 可使用 `git -c safe.directory=D:/Mine/code/thirdP/demo ...`。PowerShell 读中文用 UTF-8；Git 元数据写入或联网被沙箱阻止时使用正常权限申请，不绕过。

## 八、新会话开始时请这样做

先只读核对工作区、分支、HEAD、当前 PR #8 的状态与 CI、是否有新增上游变化，阅读相关规则；不要自动拉取合并或提交本交接文件。随后简短说明已理解的现状，等待或执行我在新会话给出的具体下一阶段任务。

## 九、2026-10-17 范围收缩完成状态（优先于上述历史实现说明）

用户授权实施 `restrict-goal-journal-permission-scope`：仅完成 backend--goal、backend--journal、backend--role-permission；认证、用户事实和报告只留三个窄接口及明确失败的默认适配器，完整认证/用户/报告业务和本轮前端登录已撤回。用户确认相关迁移未共享使用，因此撤回 V3/V7，并在新隔离 MySQL 库验证剩余迁移；没有操作旧库历史。

Q80 删除后恢复同一日志 ID、Q81 原文独立提交且报告失败不回滚均保留。默认认证 401、用户事实未接入 500、报告生成失败 502；测试替身不在生产启用，不能把当前状态理解为完整系统已接通。

本次后端 verify 46 项通过；Flutter analyze 无问题、6 项测试通过、管理端 web 构建成功；契约及客户端重新生成并验证稳定；OpenSpec 严格校验 49 项通过。旧的 8 项验证仅为历史记录。详细文件范围及证据见 `openspec/changes/restrict-goal-journal-permission-scope/verification.md` 和 `outputs/restrict-scope/`。

分支仍为 `spec-hsxxV2.0`，HEAD 仍为 `8fe911cfa7a4bbcea6a6c1e3badb1863305b39e1`；全部修改留在工作区，未暂存、提交、推送、拉取、合并、归档或部署。原有 Q80/Q81 文件哈希与实施前一致。后续开始前先只读核对实际工作区，不自动执行团队长提及的 pull/merge。

## 十、2026-10-17 用户授权合并远程 dev（更新第九节的 Git 状态）

用户随后明确要求尝试合并远程 dev，若冲突先出 Markdown 审阅。本次实时获取 dev `fc8b335da8cf638e536d93ca95842b9c4c6be88a`，包含未提交改动的试合并和实际合并均无冲突。已产生合并提交 `1d0fd82255d0b6066a1d8ca9c3e2410696f6ef1c`，仅纳入远程 9 个规格/文档文件；原有范围收缩和 Q80/Q81 修改已恢复，继续保持未提交，未推送。OpenSpec 49 项通过。详细记录：`outputs/dev-merge-review/合并结果.md`。保护 stash 和试合并临时工作树仍保留。下一会话以实际 HEAD 和状态为准，不再将第九节旧 HEAD 视为当前值。

## 十一、2026-10-17 feat-goal-journal 交付（更新前述未提交状态）

用户明确授权创建并推送远程 `feat-goal-journal`。本次以第十节合并提交为基础创建同名本地分支，将当前必要代码、测试、迁移、契约/生成客户端、Q80/Q81 决议、范围收缩方案与验收说明及本交接纳入提交。`outputs/`、缓存、凭据、技能文件和临时工作树不上传；验收文档中的 `outputs/` 路径是原验证机器的本地证据，不属于远程附件。

此次交付不新增业务行为，沿用本次已验证的 46 项后端测试、6 项 Flutter 测试和构建结果；dev 合并只涉及规格文档，合并后 OpenSpec 49 项通过。具体提交和远程推送结果应以 Git 实时核对为准。未来会话不得仅凭本次授权自动继续推送、创建 PR 或合并 PR。
