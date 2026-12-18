## ADDED Requirements

### Requirement: 旧首页地址兼容
管理端 SHALL 只保留旧首页根地址作为兼容入口，沿用会话恢复和准入流程。准入后 SHALL 将该地址替换为目标管理，不挂载旧首页，不创建返回循环。旧书签不授予新权限。

#### Scenario: 旧根地址与返回栈
- **WHEN** 管理员通过旧书签访问部署根路径 `/admins/`（应用内 `/`），完成会话恢复与准入
- **THEN** 地址替换为应用内 `/goals`，只展示目标管理，未渲染旧首页、未加载客户导入计数或日志绿墙，浏览器返回不会重复进入旧根地址

## REMOVED Requirements

### Requirement: 管理端有首页并展示统计信息
**Reason**: 独立首页退役。
**Migration**: 原地址在准入后转到 /goals，四项真实计数迁到 frontend--admin-customer-import，不再挂载首页。

### Requirement: 首页各指标取自各自实体的真实计数
**Reason**: 独立首页退役。
**Migration**: 原地址在准入后转到 /goals，四项真实计数迁到 frontend--admin-customer-import，不再挂载首页。

### Requirement: 绿墙按业务日期聚合真实日志量
**Reason**: 独立首页退役。
**Migration**: 管理端移除日志绿墙展示和读取，保留后端日志聚合能力及系统日志的独立操作统计。

### Requirement: 首页统计跨模块聚合且不建立统计表
**Reason**: 独立首页退役。
**Migration**: 原地址在准入后转到 /goals，四项真实计数迁到 frontend--admin-customer-import，不再挂载首页。

### Requirement: 绿墙及范围展示尺寸
**Reason**: 独立首页退役。
**Migration**: 管理端移除日志绿墙展示和读取，保留后端日志聚合能力及系统日志的独立操作统计。

### Requirement: 首页全量紧凑且不全局缩放
**Reason**: 独立首页退役。
**Migration**: 导入页指标保留紧凑字号及滚动，控件沿用 frontend--admin-shell 的全局约束。

### Requirement: 绿墙使用连续八个月窗口且保留范围校验
**Reason**: 独立首页退役。
**Migration**: 管理端移除日志绿墙展示和读取，保留后端日志聚合能力及系统日志的独立操作统计。
