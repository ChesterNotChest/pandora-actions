# Tasks

## 1. 合同提醒分类与行末呈现

- [x] 1.1 按 design D1 在既有合同模块实现四类稀疏提醒及公开纯分类器，保留业务日期和未停用合同规则；实现并运行 `EmployeeContractReminderClassifierTest`。对应 test-plan：`backend--employee-contract` →「到期提醒按页面人员批量读取」→「无合同与已到期明确分类」「仅停用历史与未来未生效」「多合同分类优先级」。
- [x] 1.2 在 `EmployeeContractOperations.reminders` 批量筛合法在职人员后一次读取合同，更新 DTO/OpenAPI 并重生成客户端；运行 `EmployeeContractMysqlTest` 中映射的边界/批量/账号排除测试。对应同一 Requirement →「提醒边界和批量范围」「已离职与未知人员不提示」，验证 0/1/30/31、负天数、未知/离职和查询批次数，不存派生状态。
- [ ] 1.3 同步前端模型、提醒 controller 和行末 chip，区分读取中/失败/ready，不以空响应冒充无合同；实现并运行 `employee_contract_reminder_test.dart` 与 `admin_personnel_page_test.dart` 的映射用例。对应 test-plan：`frontend--admin-personnel` →「停用下载和列表到期提示」→「批量提醒失败与分页更新」「无合同与已到期行末状态」「未生效、仅停用历史、无固定期限和已离职」「加载与失败不伪称无合同」。
- [x] 1.4 补并运行停用即将到期合同后转“无有效合同”、选择历史下载与失权/失败测试，保留原合同历史。对应同一 Requirement →「到期边界与停用刷新」「下载按所选历史合同」，按 test-plan 中现有及拟建测试分别核验断言。

## 2. 右栏原位稳定网格

- [x] 2.1 按 design D2 交付 `PersonnelFieldGridRow` 及共享字段的可选 dense/semanticLabel，默认不改变其他表单；将人员读态/编辑态接入同一网格并运行 `personnel_inline_edit_test.dart`。对应 test-plan：`frontend--admin-personnel` →「人员右栏字段与合同新建保持稳定网格」→「资料读态与编辑态同网格」。
- [x] 2.2 将合同新建草稿和只读事实接入同一标签值网格，保留历史表结构；实现并运行 `employee_contract_pane_test.dart` 的映射测试。对应同一 Requirement →「合同新建复用同一网格」「已提交合同只读且无编辑入口」「只读合同不产生写入请求」，不新增已提交合同编辑接口或动作。
- [x] 2.3 在 800 宽、2 倍字级及真实错误/多行输入下运行布局测试，核对值列起点、基础尺寸、局部扩展和动作可达；对应同一 Requirement →「800宽与两倍字级业务输入」，不压低系统字级或隐藏错误来通过测试。

## 3. 全 Web 紧凑组件与常驻明暗按钮

- [x] 3.1 以 A 已落地的共享 controller/store/scope 为前置，按 design D3 接入 `AdminApp` 的明暗模式，保留现有 Web 视觉；运行 `admin_app_font_theme_test.dart`/`admin_shell_theme_test.dart` 中的映射用例。对应 test-plan：`frontend--admin-shell` →「管理端侧栏常驻明暗切换」→「加载、登录、准备和工作区主题连贯」「管理端没有风格切换」。
- [x] 3.2 在 `core/ui/paper_density.dart` 实现通用密度数据与 scope，由 `AdminApp` 注入；按 D2/D3 扩展既有文字按钮的自然高度/命中区、图标按钮的视觉/命中尺寸分离及字段 dense，保留 APP 默认和字段标签；运行 test-plan 的共享组件及各页字段测试。对应 `frontend--admin-shell` →「管理端全Web紧凑操作控件」→「全Web控件高度与视觉命中分离」「迁移字段保留标签与语义」，core 不反向引用 admin，不启用卡通外观。
- [x] 3.3 在 `AdminSessionFooter` 登出同行右侧放常驻明暗 `PaperButton`，登出保留 `expand: true`；保存/重试复用 A，保留页面状态；运行 `admin_logout_test.dart` 和侧栏主题映射测试。对应 `frontend--admin-shell` →「管理端侧栏常驻明暗切换」→「登出与明暗切换同行常驻」「切换明暗保留页面状态」「非管理员也可见并可用」，检查 200 宽侧栏不重叠。
- [x] 3.4 按 D3 在组织、目标/归档、任务历史、审计、人员/合同、登录、加载/准备和弹窗的实际调用点接入共享按钮/字段；运行上述页面的映射用例。对应 `frontend--admin-shell` →「管理端全Web紧凑操作控件」→「表格与内容容器不压缩」「大字与局部扩展」「不使用全局缩放」，保留表格、键盘、分页和长文本阅读行为；任务历史响应修复由独立 change 承担。收尾时把审计翻页与页码、审计详情关闭、任务历史翻页、组织树展开/收起、人员表头筛选的原生 Material 控件并入共享按钮，视觉 28、命中 44，断言见 test-plan 同名场景。
- [x] 3.5 按每页当前实际标题落实字号上限，不调大标题规避；运行跨页字号测试。对应 `frontend--admin-shell` →「管理端页面标题基准」→「每页字号不超过本页实际标题」「不通过调大标题规避」。

## 4. 紧凑首页与八个月绿墙

- [x] 4.1 按 D4 收紧指标数值/图标、卡片留白、间距与异步区域最小高度，仅移除纵向撑满，保留横向等宽 `Expanded`；运行 `admin_home_page_test.dart` 的映射测试。对应 `frontend--admin-home` →「首页全量紧凑且不全局缩放」→「首页全量缩小与标题字号上限」「不无条件放大且全局不缩放」「紧凑控件不压内容容器」。
- [x] 4.2 将控制器窗口改为含当前月的连续八个自然月，截至业务今天；同步调用点并运行 `admin_home_controller_test.dart`/`journal_wall_test.dart` 的映射测试。对应 `frontend--admin-home` →「绿墙使用连续八个月窗口且保留范围校验」→「八个月窗口起止」「不造未来日期或计数」。
- [x] 4.3 缩小日格/间距/标签/图例，明确标签行高及大字行槽；删除整个统计范围展示块，保留真实日期、请求窗口与范围校验；运行 `admin_home_page_test.dart` 和 `JournalReaderBoundaryTest` 的映射测试。对应 `frontend--admin-home` →「绿墙及范围展示尺寸」→「绿墙与范围在卡内展示」，以及「绿墙使用连续八个月窗口且保留范围校验」→「八个月请求仍保留范围校验」「卡面无统计范围但数据完整」。

## Workflow follow-up

- 实现后使用官方 verify；归档前确认 A → C 的共享亮度与两份 standard delta 同步顺序，归档时维护主规格的 Anvil 映射。
