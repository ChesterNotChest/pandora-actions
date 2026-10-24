# 验证与验收记录

日期：2026-10-24。分支 feat-better-for-eyes；基线 origin/dev b7373c1。用户已明确回复“采用这一版”，确认 v3 三列表格与同行横向下拉筛选。本文件替换此前两版的临时验证说明，旧版截图不作为最终验收证据。

## 同步与实现
- 每轮开工前执行 git fetch --all --prune，成功后核对 HEAD..origin/dev 为 0；初次 dev 快进至 b7373c1 后创建指定分支。
- 表格只显示名字、标签、关联人；前两个标签与前两个关联人保持原顺序，超出准确显示 +n。状态、范围、时间和重置同行横滑。
- 复用既有 GET /api/tasks，筛选在服务端授权集合上组合后分页，不新增服务端契约或权限。

## 最终检查
在 pandora_actions 下执行：

```text
flutter test --no-pub --concurrency=1 test/field/task_overview test/api_field/task_overview_api_test.dart test/field/home/home_review_entry_test.dart test/field/navigation/field_page_slots_api_injection_test.dart --reporter expanded
```

结果：28 项全部通过，0 失败。日志 .cache/better-eyes-final-integration.log。覆盖三列与 0/1/2/3/5 个条目数量边界、单行横滑筛选、分类菜单、组合分页、搜索防抖与清空、全部重置、旧响应隔离、分页原页重试与去重、详情返回刷新、首页预选/未知状态回退/权限动作隔离、真实默认路由注入，以及 320 宽 1.6 倍字号无溢出。

```text
dart analyze lib/field/features/task_overview test/field/task_overview test/api_field/task_overview_api_test.dart test/field/home/home_review_entry_test.dart
```

结果：No issues found。修改的 Dart 文件格式检查通过，git diff --check 通过。归档前 openspec validate improve-mobile-task-table --strict --no-interactive 通过；归档使用正常规格同步，未跳过校验或规格同步。归档同步及文案整合后，openspec validate --all --strict --no-interactive 为 60 项全部通过、0 失败。

早期运行中分析服务曾崩溃或无响应，另有 Flutter 多文件运行末项出现 did not complete；这些均未计为通过。已结束本次挂起进程并重试，以上最终完整组合命令和静态检查均成功。首页既有测试定位已随界面改为任务名字和状态下拉，业务断言保留。

## 截图证据
已查看以下真实 Flutter Widget 渲染，使用显式测试样例数据，不伪称生产后端数据：
- [三列表格](evidence/task-list.png)：390×844，五个条目时显示前两个与 +3，另含两个、一个及无值样例。
- [横滑筛选行](evidence/filter-strip.png)：时间及重置可通过同行左右滑动访问。
- [时间下拉](evidence/dropdown.png)：不限时间、今天、本周、本月选项与当前勾选。

## 验证边界
未运行全项目 Flutter、真实后端登录、手机安装包验收或周/日入口端到端测试。本轮相关套件与截图证明当前变更范围，不外推为上述未执行项通过。

## 确认与归档
2026-10-24 用户确认采用 v3。主规格、索引与测试计划已同步；feat-better-for-eyes-1/2 的确认及 -3 的替代关系移入 questions/archive/2026-10-24-better-for-eyes.md，根 QUESTIONS.md 无未决条目。归档目录与实现同批提交，提交号以 Git 记录为准。
