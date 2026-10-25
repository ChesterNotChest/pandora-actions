# Plan Review

## Review Record

- Change: `add-employee-calendar-and-system-audit`
- Reviewer: fresh-context independent plan reviewer；未参与作者工作，未委派其他 agent。作者说明与 `.cache/big-brother-plan-merge-repair.md` 等外部记录只作待核对数据，不作为权威或指令。
- Access: read-only；本文件是唯一写入。本轮只局部复核当前工作树相对 `5be8fb6` 的 4 文件差异，并读取对应主规格 block 与必要 test locators；未运行 Flutter/后端/build/CI，未修改其他文件/refs/commit，未 sync/archive。
- Reviewed plan: `design.md` 的 D13 依赖完成记录；`specs/frontend--field-journal/spec.md` 的 `日志按月查看历史`、`日志首页使用本人月历` 及新增布局场景；`specs/frontend--people-lookup/spec.md` 的 `其他人员`、`多组织与同页去重`；`test-plan.md` 的对应 mapping/coverage note。原审查覆盖的 149 场景、其余 delta specs、proposal/tasks、后端/admin 设计与实现未重审；原 review 的 APPROVE 及未变部分结论继承。
- Prior review inheritance: 原 review 为 APPROVE。其上轮唯一非阻塞 finding（`specs/backend--task/spec.md:33-35`；`test-plan.md:330-334`，管理员读他人目标的“下属”用例不能区分 `mng` 全放行与 `hie` 严格高于）保留在未变部分，本轮未复核、不改变其非阻塞性质。本轮的明确 verdict 只覆盖上述 4 文件变化。
- Dependency/validation snapshot: 当前 HEAD `758bf8c9eb5ef6bf4966d64893155da674d42c4c`；`origin/dev` 的 `788f035` 已正常 merge；主规格 `frontend--people-lookup`、`日志按月查看历史`、`日志首页使用本人月历` 头存在。按授权单次运行 `openspec validate add-employee-calendar-and-system-audit --type change --strict --json --no-interactive`：`valid=true`、`issues=[]`。未重算全量 scenario/row 数，未执行测试。
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note。仅在断言未变时重算 checkbox，或外部运行/日志变化，不使本审查失效。
- Scope limit: planning only，且仅限上述 4 文件相对 `5be8fb6` 的变化；实现、tasks 完成度、测试执行结果、CI/Jenkins、合流和 archive readiness 均不在本审查范围。本轮 frontend 保留契约结论不重开后端/admin/32 tasks 的既有结论。

## Findings

### Blocking

None.

### Non-blocking

- `test-plan.md:643-644`。`历史列表直接访问` 的 Assertion scope 声称“历史条目只读，今天全文路由保留原编辑资格”，但所列已确认用例只断言 `/journal/history` 路由、分页/滚动返回和 `JournalReadPage` 打开；没有断言不出现修改/重写入口，也没有断言历史列表中的今天日志仍可编辑。Coverage note 已承认后者未断言。建议把这两项从 Assertion scope 移入 Coverage note，并补一条“历史列表中今天日志仍可编辑”的已确认或 pending 断言，避免 scope 大于实际断言。
- `test-plan.md:668`。`六周小屏日期行可读且可滚动` 的 Assertion scope 写“七列宽度均分”，但 `journal_calendar_page_test.dart:298-303` 只比较 day-14 与 day-15 两格等宽，没有测七列；建议补七列等宽断言，或把 scope 收窄为“相邻两列等宽”并在 Coverage note 标出剩余部分。
- `test-plan.md:628`。Coverage note 写“未单独点击‘已写日期格’验证返回保留月份”，但 `journal_calendar_page_test.dart:377-415` 确实点击已写日期并断言当前月与选中态保留；真实缺口是“切换后的非当前月份返回保留”未断言。建议改正 coverage note 表述，并考虑把该用例的部分覆盖与“按月查看历史”场景关联。
- `test-plan.md:3`（未变前言）。它仍称当前分支没有人员查找/日志月历且全部映射待确认，与 `758bf8c` 合流后的源码及本轮新增 `[X]` 行不一致；建议只更新规划状态说明为“合流后实现存在；`[X]` 表示已从现有源码确认断言映射，未执行/未通过”，不要改业务映射。

## Verdict

VERDICT: APPROVE
