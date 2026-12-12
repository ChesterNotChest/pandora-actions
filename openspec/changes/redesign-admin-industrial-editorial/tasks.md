# Tasks

## 1. 实施前核对

- [ ] 1.1 更新远端并检查最新 origin/dev 与本 change、组织 API 修复和 Web 加载优化的重叠，保护未提交内容；记录依赖和冲突处理结果。
- [ ] 1.2 对照稳定参考图测量 1600×1000 布局，并核对 1600×900 的首页、目标与日志既有约束；记录十个状态的截图基线。

## 2. 管理端公共框架与首页

- [ ] 2.1 实现管理端浅色主题、组件和导航视觉，验证键盘焦点、禁用及加载状态；运行 `test/admin/ui_audit/industrial_editorial_style_test.dart` 对应 `standard--frontend-visual-style` 的「管理员 Web 工业编辑视觉例外 / 管理端浅色外观」。
- [ ] 2.2 验证员工端 classic、cheerful 浅深色与管理端主题隔离，运行 `test/field/style/industrial_editorial_isolation_test.dart`；覆盖 `standard--frontend-visual-style` 的「管理员 Web 工业编辑视觉例外 / 员工端不受影响」及测试计划中公共视觉场景。
- [ ] 2.3 改造登录与首页并保留五项真实指标及首页尺寸约束；运行 `test/admin/ui_audit/industrial_editorial_regression_test.dart` 中 `loginAndHomeRenderRealMetrics`，覆盖 `frontend--admin-reference-appearance` 的「管理端参考图视觉 / 登录和首页」。
- [ ] 2.4 扩展截图测试采集登录与首页，在 1600×1000 对照参考图并检查 1600×900、窄屏、大字和深色可用性，记录结果供用户审核。

## 3. 人员与组织

- [ ] 3.1 改造人员列表、人员详情及合同视图，运行 `industrial_editorial_regression_test.dart::personnelSelectionAndContractActions`，覆盖 `frontend--admin-reference-appearance` 的「管理端参考图视觉 / 人员及合同」，采集两种状态截图。
- [ ] 3.2 改造组织架构及部门归档，运行 `industrial_editorial_regression_test.dart::organizationSelectionAndArchiveDialog`，覆盖「管理端参考图视觉 / 组织及部门归档」，采集组织与归档弹窗截图。

## 4. 目标、日志及历史

- [ ] 4.1 改造目标管理和目标归档，运行 `industrial_editorial_regression_test.dart::goalConfigurationAndArchiveNavigation`，覆盖 `frontend--admin-reference-appearance` 的「管理端参考图视觉 / 目标与归档」，采集两张截图并验证 1600×900 底部操作可见。
- [ ] 4.2 改造系统日志和任务历史，运行 `industrial_editorial_regression_test.dart::auditFiltersAndHistoryVersionSelection` 及 `auditDetailRedactsAndReflows`，覆盖「管理端参考图视觉 / 系统日志及任务历史」和「展开日志」，采集两张截图并验证筛选、响应式及脱敏复制。
- [ ] 4.3 运行 `industrial_editorial_regression_test.dart::legacySystemRouteShowsNotFound` 和 `adminNavigationPreservesPermissionAndData`，覆盖 `frontend--admin-reference-appearance` 的「管理端参考图视觉 / 查看运行环境」和「浏览管理端」，验证旧地址、权限与筛选分页排序。

## 5. 验收

- [ ] 5.1 运行测试计划中的已实现检查、Flutter 管理端回归测试及 `openspec validate redesign-admin-industrial-editorial --strict`；对所有十个画面及深色、窄屏截图进行逐项比对，记录结果。
- [ ] 5.2 将截图提交用户审核并根据反馈修正；任何规格或测试计划语义变更后先重新独立审阅，再继续实施。
- [ ] 5.3 截图审核通过后执行官方 verify，处理发现的问题并完成提交；验证无无关改动。

## Workflow follow-up

- 官方主规格同步成功后，按 anvil-test-plan 更新各受影响 capability 的 sidecar，再执行归档。
