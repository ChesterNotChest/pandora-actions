# Plan Review

## Review Record

- Change: fix-app-task-create-and-theme
- Reviewer: 独立全新上下文审查者（DeepSeek Harness / deepseek-flash），未参与本计划作者工作；本次按修正后的实际文件重新独立核对，未以作者修复声明替代阅读。
- Access: read-only; this file is the only write.
- Reviewed plan: proposal.md, specs/backend--task/spec.md, specs/backend--customer-task/spec.md, specs/frontend--field-task-detail/spec.md, specs/frontend--field-profile/spec.md, specs/standard--frontend-visual-style/spec.md, design.md, test-plan.md。
- Read-only context: 相关主规格与实现（任务创建页、任务 API 映射、`CustomerTaskOperations`/`TaskOperations`/`TaskService`、客户仓储、主题控制器、`PaperButton` 及现有测试）；仅用于核对可行性，不评判实现完成度。
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. Implementation, task completion, test execution, and archive readiness are out of scope.
- Re-review scope: 修正后的 proposal、specs、design、test-plan 已逐项核对；此前 review 的客户重复标识、`bindForNewTask` 与客户/任务错误区分、`contextLoading`、配置测试映射、旧载荷服务端映射、无障碍/Expanded、两端明暗 Coverage note、Context/Risk 旧 `bind` 措辞和全部构造器调用点等项均已闭环；本次未发现新增业务或测试规则。
- Cross-change check: A 的 standard delta 修改“员工端风格由程序统一配置”并新增“两端明暗偏好可显式覆盖系统并独立保存”；C 只修改“两端共用视觉语言并适应各自操作环境”，两者没有同名 Requirement 相互覆盖，A→C 顺序可成立。

## Findings

### Blocking

None.

### Non-blocking

None.

## Verdict

VERDICT: APPROVE

## 实现审查

- 审查人：Codex；实现由 DSH 完成，审查逐项对照本 change 的规格、design、tasks 与 test-plan。
- 审查范围：本分支相对 `cffb9415` 的最终实现，覆盖 7 个 Requirement、41 个 Scenario；12/12 项任务完成。
- 创建资格：读取中、读取失败、普通人员无部门和顶层人员未选部门分别处理；按本轮纠正，无部门在新建入口提示“当前不属于任何部门”且不导航，服务端部门限制保持有效。
- 客户选择与事务：候选仅来自本人有效授权；创建页多选、详情单选复用选择器；客户可不选；创建请求只提交一次。锁前预检、锁后当前读和任务 edit 复核分开，客户错误定位 `customerIds`，任务冲突保持原类别。
- 回滚核对：并发撤销第二个客户授权时，首个客户关系已进入写入路径，随后任务、关联人、初始标签、客户关系和通知整体回滚；不增加客户审核或通知。
- 主题与契约：OpenAPI 与客户端按现有命令生成；共享明暗 store/controller/scope 与风格使用独立键；开屏和员工端接入同一偏好源。两个紧凑共享按钮保留独立忙态、失败重试、窄屏大字操作和业务状态；明暗按钮复用 `toggle`。
- 审查修正：字段错误归并仅限 `customerIds[数字]`；补强迟到撤权的部分写入回滚断言；补齐设计中的 `toggle` 和明暗切换后的实际滚动偏移断言。均已复测。
- 验证：后端目标组 81 项、Flutter 目标组 273 项、非法构建配置专用 1 项通过；主题修正后 17 项和滚动断言专用 1 项复测通过。静态分析、OpenSpec 严格校验与差异空白检查通过。
- 结论：未发现阻挡项，按分工 A 提交 PR，Web 接入由 C 分工承接。

VERDICT: APPROVE

## 2026-12-04 新建入口与详情展示纠正复核

- 审查人：Codex；本轮实现由 DSH 完成，继续使用本 change。
- 入口：共享新建动作在导航前读取既有创建上下文；普通无部门用户只看到“当前不属于任何部门”，不进入创建页、不提交任务。外壳必须注入该动作，无缺省裸导航。
- 路由：直接访问 `/task/new` 使用同一部门事实和派生判断；无部门不构建表单，读取失败可重试，入口传入的有效上下文直接复用。
- 展示：任务详情不显示所属部门或裸部门 ID；有部门人员正常创建，创始人及管理员仍显式选择部门。
- 范围：保留客户多选及事务、主题偏好、服务端权限锚点并集、固定所属部门约束；原 change 与正式主规格已定向对齐。
- 验证：DSH 的入口、创建页、详情、外壳、返回和 API 相关 166 项用例通过；父代理独立检查上述代码与规格差异。

VERDICT: APPROVE
