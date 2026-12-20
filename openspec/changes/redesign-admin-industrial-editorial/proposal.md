# Proposal

## Why

当前计划依据旧拼图，未覆盖现有客户导入页，并与管理端主题、共享登录及组织和日志的颜色约束冲突。以十张 v2 SVG 统一管理端浅色视觉，将首页统计迁至客户导入，并明确新的默认落点。

## What Changes

- **BREAKING** 撤下独立首页和日志绿墙。登录成功和旧根地址 `/` 转入 `/goals`，四项实时指标迁到 `/customer-import`，已有业务深链保留。
- 在现有管理端浅色主题内更新品牌、侧栏、面包屑、表单和数据区。共享登录页只调整管理端布局，员工端不变。
- 对照十张图验收登录、目标、客户导入、人员及合同、组织及部门归档、目标归档、系统日志和任务历史。
- 以实际业务合同约束静态稿，保留深色模式、紧凑控件、键盘和窄屏操作。统一日志统计位置与当前自动分页实现，移除旧手选页大小条款。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

- `frontend--admin-reference-appearance` 采用 v2 参考图并明确各页面可观察行为。
- `frontend--admin-shell` 调整默认路由与六个导航入口，更新唯一浅色主题，保持切换路径和状态。
- `frontend--admin-home` 保留旧地址兼容合同，移除独立首页、旧统计展示、绿墙和页面布局要求。
- `frontend--admin-customer-import` 承接四项实时指标与独立刷新，区分普通失败、授权拒绝和会话变化。
- `frontend--client-entrypoints` 允许同一登录实现按端适配品牌布局。
- `standard--frontend-visual-style` 统一管理端明暗轮廓，保留深色色板、图标和员工端基线。
- `frontend--admin-organization` 更新组织分区底色，保留层级和操作。
- `frontend--admin-operation-audit` 对齐独立统计区位置与汇总卡外观，保留统计口径。同页右侧显示所选操作的安全详情与快照字段中文释义。

## Impact

Flutter Web 管理端、共享登录与主题组件、相关测试和参考资产。无新接口、权限、持久化状态或运行时资源依赖。此 PR 仅更新计划，实施及截图审核另行执行。
