# 验证记录

- 远端：已执行 git fetch --all --prune；指定分支 origin/feat-B-log&apperence 为 d0fcc34d。
- OpenSpec：openspec validate restyle-admin-reference-previews --strict 通过。
- 系统页：28 项测试通过，含运行事实、正文返回、窄屏、字体放大与键盘操作。
- 人员：回归运行 146 项通过；其中未完成的 5 项表单测试单独运行全部通过。
- 页面截图：八项在多个迭代中通过；最新批次七项通过，组织页出现一次运行异常，独立重跑通过。不得据此宣称完整回归通过。
- 构建：release 默认优化及 O1 均遇 Dart 原生进程崩溃；完整日志 .cache/admin-reference-build.log。静态分析也出现同类进程崩溃，尚未取得通过证据。
- 截图位于 .cache/ui-audit/admin-pages/，1600×900；历史文件名中的 1366x768 尚未改名。
- 尚待：完整回归、浏览器运行验证、逐图视觉审核、用户审核、提交推送、规格同步归档及 dev PR。

## 2026-11-05 更新
- 单处理器核心运行使 SDK 静态分析及正式构建正常完成；未改动项目的发布配置。
- 正式管理端最新 release 构建成功：.cache/admin-reference-release-final.log。
- 完整管理端回归 765 项通过、1 项失败；唯一失败为测试点击滚动区外部门成员按钮，修正滚动定位后该组 25 项全部通过。
- 浏览器独立预览已验证人员搜索、详情查看与系统信息导航；数据来自现有测试替身，仅在本地预览中使用。
- 本地预览入口位于 pandora_actions/.cache，禁止纳入正式提交。

## 最终验收检查
- 当前代码 flutter analyze --no-pub：No issues found。
- 当前代码完整 test/admin 回归：766 项全部通过（.cache/admin-acceptance-regression.log）。
- 最新截图由本轮完整回归生成，位于 .cache/ui-audit/admin-pages。
- 当前代码正式 release 构建通过（.cache/admin-acceptance-release.log），使用 /admins/ 基础路径且不依赖外部字体CDN。
