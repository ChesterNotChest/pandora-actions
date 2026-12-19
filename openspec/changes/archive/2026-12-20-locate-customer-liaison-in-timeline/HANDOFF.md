# DS 开发交接 · 从通知定位客户对接记录

请在 D:/Mine/code/thirdP/demo-liaison-timeline 的 feat-locate-customer-liaison 上接手，基线 origin/dev d907d3c1。规划文件在当前工作区，尚未提交。不要重置、另切 dev 或操作旁边的 demo。先按 AGENTS.md 执行 git fetch --all --prune 并检查 git status -sb。

## 开始
本分支已同步三份主规格及映射。活动 Change 已通过独立计划审查，业务代码、生成客户端和测试均待实现。阅读本目录 proposal、specs、design、test-plan、review、tasks，执行 openspec instructions apply --change locate-customer-liaison-in-timeline --json，按 openspec-apply-change 开发。任务与测试映射分开勾选。计划语义或测试定位变更后先重新独立审阅。

## 实施顺序
1. 服务端从 CustomerLiaisonRepository 和现有单条 Controller 追到服务层，按授权及状态计算位置。沿用原单条 GET，positionSize=20 时附加 positionPage、positionIndex，均从零计数。不加表。更新 pandora_server/openapi.json、pandora_actions/openapi/openapi.json 并按仓库流程重新生成客户端。
2. APP 从 notification_pages.dart、field_page_router.dart 沿 liaisonId 进入 customer_api_repository.dart 和 field_customer_detail_page.dart。移除独立 _focused 插卡，定位入口不并发加载第零页。使用专用双向分页状态，普通入口不变。调整 customer_liaison_test.dart 中明确要求末条对齐的旧断言。
3. 用 65 条可见记录加隐藏项，点击第 42 条通知。应只请求单条和第 2 页（每页 20），第 42 条仍在第 41、43 条之间，原位展开，约 2.5 秒后取消高亮。向上加载第 1 页，向下加载第 3 页，跨页同日节点只保留首条。另测失权、漂移、切换、原位审核及普通入口。

## 验收
- 在 pandora_server 配置隔离 MySQL 测试库并启用 PANDORA_MYSQL_TEST，再运行 mvn "-Dtest=CustomerLiaison*Test" test。检查真实执行数与跳过数。
- 在 pandora_actions 运行 flutter test test/field/customers test/field/notifications test/customer_api_contract_test.dart，检查生成契约和新增交互。优先扩展现有测试，按计划核对定位名称。
- 按仓库流程给出普通入口、深页定位和跨页浏览截图，分别报告执行、跳过与遗留问题。完成后做官方 verify，主规格已同步，归档前核对差异，避免重复追加。未经用户确认不要提交、推送或归档。
