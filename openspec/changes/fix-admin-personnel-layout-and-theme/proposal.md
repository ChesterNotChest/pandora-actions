# Proposal

## Why

Web 人员表目前只在后端返回 0–30 天时显示到期提醒；无合同、已到期和仅有停用历史没有明确行末事实，加载中或读取失败又容易被误读成“没有合同”。人员右栏资料读态与编辑态使用不同字段结构，切换输入时布局明显跳动。管理端首页和绿墙组件偏大，绿墙只显示最近 12 周且卡面带“统计范围”面板；管理端也没有常驻的白天/夜间切换。

## What Changes

- 劳动合同批量提醒只新增必要事实：无合同、已到期、仅有停用历史时无有效合同，保留即将到期的 0–30 天；未来未生效、无固定期限、已离职和未知 id 不产生提醒项，不逐人查询，不为提醒新增状态列或写事实。
- 人员表行末按明确事实显示：0 天显示“合同今天到期”，1–30 天显示“合同将在X天后到期”，无合同/已到期/无有效合同分别显示明确文字；加载中与失败显示各自状态，绝不伪装成无合同。
- 人员右栏资料读态和编辑态共用标签列+值列网格；合同新建表单复用同一网格。读态切输入、错误提示和合法换行只扩展当前行，不引起全页重排；已提交合同保持只读，不提供编辑入口，只有新建草稿可编辑。
- Web 管理端保留现有 `adminLight`/深色主题与视觉，不引入新主题或平行组件；文字与图标动作复用既有 `PaperButton`/`PaperIconButton`，不启用 `cartoon`。侧栏底部登出按钮同一行右侧常驻白天/夜间切换，复用 A 提供的共享明暗 controller/store。
- 全 Web 管理端布局收紧：首页、人员/合同、组织、目标/归档、任务历史、审计、登录、加载/准备及页面内弹窗统一使用共享密度 scope；按钮/输入/选择常规视觉高度不超过 28（页面实际 logo 高 44 的 2/3≈29.3），图标按钮视觉 28/命中 44/48；每页以本页实际标题字为上限，不调大标题规避。不无条件放大组件，不用全局 Transform/网页缩放，也不压缩表格、图表或内容容器来满足控件上限。大字级允许局部增高和滚动。
- 首页全量整体缩小；绿墙改为含当前月的连续 8 个自然月（当前月前 7 个月 1 日至今天），不造未来日期或计数；删除卡面“统计范围”面板，但保留请求窗口、范围接口和后台日期校验。
- 不修改 `optimize-admin-web-loading` 的 active change，不涉及工资、通知扩展、部署、CI、APP 合同入口或源码实现。

## Capabilities

### New Capabilities

- 无。

### Modified Capabilities

- `backend--employee-contract`: 批量提醒返回明确分类与边界规则。
- `frontend--admin-personnel`: 行末合同状态、人员右栏/合同新建紧凑网格与已提交合同只读。
- `frontend--admin-shell`: 侧栏常驻明暗切换、现有 Web 视觉保留与紧凑控件/标题上限。
- `frontend--admin-home`: 首页整体紧凑、八个月绿墙窗口及移除卡面统计范围。

## Impact

- Flutter：`admin/features/personnel/*`、`admin/pages/admin_personnel_page.dart`、`admin/features/home/*`、`admin/pages/admin_home_page.dart`、`admin/features/organization/*`、`admin/features/goal/*`、`admin/features/goal_archive/*`、`admin/features/task_history/*`、`admin/features/audit/*`、`admin/pages/admin_*_page.dart`、`admin/shell/*`、`admin/loading/*`、`admin/admin_app.dart`、`core/auth/login/shared_login_page.dart`、`core/ui/paper_density.dart`、`core/ui/paper_button.dart`、`core/ui/paper_icon_button.dart`、`core/ui/paper_fields.dart`、`core/ui/paper_date_field.dart` 的使用点及生成客户端。
- 服务端：`EmployeeContractDtos`、`EmployeeContractOperations`、`EmployeeContractStatus`/新分类器、`EmployeeContractRepository`、OpenAPI 快照；绿墙仅检查既有日期范围校验，无新增后端窗口限制。
- 测试：合同状态/提醒、人员表行末、右栏与合同新建布局、首页紧凑/八个月绿墙、侧栏主题与管理端视觉回归。
- 不涉及工资、通知扩展、部署、CI、APP 合同入口或源码实现；其他已提交 change 不动。
