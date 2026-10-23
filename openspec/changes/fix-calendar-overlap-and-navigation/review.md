## Review Metadata

- **Review round**: 2（final RC1–RC4 re-check；未另开全审）
- **Prior round**: REVISE（第 1 轮：4 Critical / 5 Moderate）→ APPROVE_WITH_CHANGES（第 2 轮：RC1–RC4）。作者已应用全部 4 项；本轮只复核这 4 项，全部通过，无 open Critical/Moderate，`CHANGES_APPLIED: yes`。
- **Reviewer context**: fresh-context DSH reviewer（deepseek-official；未读取作者会话/转录）
- **Tool restrictions**: 只读规划 artifacts、主 spec、主 test-plan；唯一写入为本文件；未运行 Flutter/Dart 测试、未 commit；仅运行 `openspec validate` 只读校验
- **Artifacts reviewed**: `proposal.md`、`design.md`、4 个 delta spec、4 个受影响主 spec、`QUESTIONS.md`、4 个主 test-plan；作者报告 `.cache/fix-calendar-overlap-specification-report.md`。本轮不重审无关源码；真实源代码仍待实现，不作为规划 gate failure。
- **Staleness**: 本结论只适用于下表列出的精确字节，且只覆盖 RC1–RC4。任何后续对 proposal/design/specs/test-plan 的编辑都会使本结论失效；实现阶段的源码变化不改变本规划结论。

### 审查文件 SHA-256（本轮磁盘实际字节）

| 文件 | Bytes | SHA-256 |
|---|---:|---|
| `openspec/changes/fix-calendar-overlap-and-navigation/proposal.md` | 2017 | `4003d559620b7015fb3ed9a52f41e929962ec591d7f269f549d2aa538c553d81` |
| `openspec/changes/fix-calendar-overlap-and-navigation/design.md` | 24175 | `018d224b7ac9e432f6a49b3a2f5afea31657708f22b5fd457db9fc995373f057` |
| `openspec/changes/fix-calendar-overlap-and-navigation/specs/frontend--field-calendar/spec.md` | 29875 | `f0f972b489aa7f5a2a10bcff6a51b6ef554fbda0fe13968745b42553d5cfeeae` |
| `openspec/changes/fix-calendar-overlap-and-navigation/specs/frontend--field-home/spec.md` | 4350 | `d413a2d61b2ae41dc2ba51adfd4c8c17ad828344495ce6e6646fcd37d36c7234` |
| `openspec/changes/fix-calendar-overlap-and-navigation/specs/frontend--field-home-expanded/spec.md` | 2822 | `79da1e0c329cb0af1e89892aff7720f12d2768099b7d985bcc4414857fe1ee4d` |
| `openspec/changes/fix-calendar-overlap-and-navigation/specs/frontend--field-task-overview/spec.md` | 5305 | `623041fefb468150c87550c7b1bd3db82ec328e925474db5b4ebf84fd900eaf8` |
| `openspec/specs/frontend--field-calendar/spec.md` | 69221 | `5c1b64d1e5eef3f450c0d02a57bf5cc9d64a84415369b2d7eaa0fa37e50c9114` |
| `openspec/specs/frontend--field-home/spec.md` | 28044 | `c7b074ce8b0b01c0bb31bf1d67496aeda928cdcba06fef66142a1ec231e6d932` |
| `openspec/specs/frontend--field-home-expanded/spec.md` | 6479 | `f6a93af1b7ea228df8634d8920b34b9c80636d7adeb4ff07e2264c4fb44a928a` |
| `openspec/specs/frontend--field-task-overview/spec.md` | 10828 | `7b2f69db47665fac8f41870cfefcf1fc5701fb5aea405371b54c4cde51875165` |
| `QUESTIONS.md` | 9728 | `6acec261fbdcac2333f2ae43e939fc2bda2abfa444748a1ac0f58300e89e8180` |

RC3 主 test-plan 证据（内容已标注历史/待运行）：

| 文件 | SHA-256 |
|---|---|
| `openspec/specs/frontend--field-calendar/test-plan.md` | `4eb394fbc5cc1880092098d862fb9e13610240995c4964ebcda273148c8c992e` |
| `openspec/specs/frontend--field-home/test-plan.md` | `7cfad1bdd198a9635cd395f7d8d47b1c0cc0f119c0ac4b59a7ee5944439ea5e5` |
| `openspec/specs/frontend--field-home-expanded/test-plan.md` | `f028c64978c5ff6149cbd38d1db2093b8d2674284e6c2e14b767706345fe5fcd` |
| `openspec/specs/frontend--field-task-overview/test-plan.md` | `9bc6785f7168b8ad1cafeacf7739cbf6bda54d5d1e89af0ac71f64a7e4704599` |

## Final Re-check of RC1–RC4

| RC | 应用后的实际证据 | 复核结果 |
|---|---|---|
| RC1 浮窗详情复用既有路由与依赖 | `design.md` D5 L166：点击项复用 `FieldPageActions.openTaskDetail`，使用当前 `FieldPageDependencies` 快照，测试必须断言真实标题/起止。delta calendar L328、L336–340 与主 calendar L754、L762–766 已同步：详情显示真实任务内容，不落入 unavailable，不新建详情路由。 | **通过** |
| RC2 浮窗名单可区分真实起止 | delta calendar L306 明确每项显示任务真实完整起止（不是聚合段），并覆盖跨多个聚合段；L314–318 用 A 09:00–14:00、B 10:00–11:00、C 12:00–13:00 和长标题，断言两个浮窗中 A 均为 09:00–14:00，按查询顺序去重、长标题换行、段外不混入。主 calendar 同步。 | **通过** |
| RC3 主 test-plan 旧证据清理 | `frontend--field-calendar/test-plan.md` L7 声明历史行/hash 仅属当时版本，L82–84 将旧并排/短任务契约标为已被替换、新场景统一待运行；`home` L7、L37–39 将旧铃铛两行标待运行并说明旧契约为历史；`home-expanded` L7、L15、L21–23 标待运行并指出旧用例未断言真实详情；`task-overview` L7、L26–28 新增初始状态/空态/失败等待运行说明。旧并排/短任务表格行已删除或标为历史/待运行，不再声称当前已覆盖。 | **通过**（历史 hash 选择标注为“仅适用于当时版本”，不伪造当前通过；当前整数 hash 以本表为准） |
| RC4 strict 长文本机械修复 | 本轮实跑 `openspec validate --specs --strict --json`：**54/54 通过、failed 0、0 warning、exit 0**；`openspec validate fix-calendar-overlap-and-navigation --strict --json`：**1/1 通过、issues 0**。四个要求（calendar `requirements[21]/[24]`、home `[2]`、home-expanded `[1]`）正文已缩短/拆分；主 spec 与 delta 的现有场景名/数量一致（7/6/9/4），未删除或改写 GWT。 | **通过** |

## Findings

### 🔴 Critical (blocking)

无。

### 🟡 Moderate

无未关闭项。RC1–RC4 均按上述证据复核通过；本轮未发现新的 Critical/Moderate。

### 📌 Suggestions

本轮不新增非阻塞需求。第 2 轮已有的非阻塞建议保留为历史记录，不作为本轮 `CHANGES_APPLIED: yes` 的条件。

## Verdict

VERDICT: APPROVE_WITH_CHANGES

人工结论：RC1–RC4 已全部应用并复核通过；无 open Critical/Moderate，下游 test-plan/tasks 可继续。

## Required Changes (if APPROVE WITH CHANGES)

1. ✅ **补日历浮窗详情的路由/依赖合同**：D5 复用 `FieldPageActions.openTaskDetail`；delta/主 spec 已含真实内容场景；不再新建详情路由。
2. ✅ **让浮窗名单场景可区分真实起止与段起止**：新增“跨多个聚合段”场景，A/B/C 真实起止、顺序、去重、长标题、段外排除均已覆盖。
3. ✅ **同步主 test-plan 证据**：旧并排/短任务行已移除或标历史；新场景统一标“待运行”；旧 SHA256 明确标注仅适用于当时版本，当前 hash 见本文件。
4. ✅ **机械缩短/拆分 4 条超长 Requirement**：strict 主 spec 54/54、change delta 1/1、0 issues；业务语义与现有 GWT 场景保持不变。

CHANGES_APPLIED: yes

## Rebuttals

- **作者应用与复核**：作者报告与磁盘一致；reviewer 只对 RC1–RC4 逐项复核，未重审无关源码或新增产品需求。四项均 accepted by reviewer。
- **第 1 轮 RC1–RC6**：此前接受的导航 scope、主 calendar 旧条款、短任务冲突、铃铛语义、48dp/72/12、overview/Q3 结论不变；本轮 RC3 对旧 test-plan 证据的清理不改变这些结论。
- **未运行实现测试**：本轮只做规划复核与 `openspec validate`；真实 Flutter/Dart 实现测试仍由后续实现阶段提供，符合“规划不作为实现 gate failure”。
