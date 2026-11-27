# Tasks

## 1. 共享加载浮层清理

- [x] 1.1 按 design 删除 CalendarStatusStrip 加载分支及所有消费者加载文案，保留失败/拒绝/截断和重试；更新月周、每日事项及首页现有测试，执行 test-plan 对应 calendar 与 daily-plans 全部 Scenario 的三个套件。

## 2. 详情与共享按钮

- [x] 2.1 在 PaperButton 落实共享紧凑卡通外观与原交互，补 paper_button_cartoon_test.dart 的三个具名测试，覆盖 standard--frontend-visual-style 的三条 Scenario 并运行。
- [x] 2.2 完成身份双卡、标签动作同卡及标签嵌入，补 task_detail_page_test.dart 三个具名测试及原业务交互回归，覆盖 frontend--field-task-detail 的三条 Scenario；DSH 实施、主代理审查。

## 3. 集成验证

- [x] 3.1 运行 Flutter analyze 与全量测试，修复不符；核对办公/卡通、浅深、窄屏大字实际布局并给出可查看截图，按钮保持紧凑；不记录回归报告。
- [x] 3.2 按官方 verify 核对变更、映射和线性分支关系，准备完整可提交差异。

## Workflow follow-up

- 提交并推送线性承接 journal-report 的 frontend 分支，创建一个待审 PR。
