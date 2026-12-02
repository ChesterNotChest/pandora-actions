# Design

## Context

依赖 `redesign-admin-personnel-workspace` 已提供的选中员工和右栏，及 A 的七组接口。员工 APP 不做任何劳动合同展示；Web 登录已对其它职位开放，所以必须按 ectr 明确限制为管理员，而不是依能登录后台推断有权。

实施分支 `feat/employee-contract-web`；A 为后端和生成客户端唯一 owner。preview.html 中合同管理布局、顶部动作和PDF20MiB已经确认；它只演示交互，不表示真实上传。

## Goals / Non-Goals

**Goals:** 右栏原位管理、历史选择、创建前置校验及上传成功门槛、不可逆停用、批量到期提醒。

**Non-Goals:** APP合同、修改已提交合同、恢复停用、公开直链、第二个员工页面/路由、重新设计OSS客户端。

## Decisions

### D1. 文件与两分工边界

```text
pandora_actions/lib/admin/features/personnel/
  employee_contract_models.dart
  employee_contract_repository.dart
  employee_contract_controller.dart
  api/backend_employee_contract_repository.dart
  widgets/employee_contract_pane.dart
```

只有一个完整合同 pane，不按状态/历史每行拆文件；内部私有 widgets 可留同文件。`AdminPageDependencies`/backend依赖工厂注入端口，`admin_personnel_page.dart` 选择右栏模式并将 userId 传入。复用 A 的生成 API，不在 UI 手写 HTTP。现有人员列表模型不混入合同字段，提醒controller按userId单独持有本页映射。

### D2. 合同窗格及默认选择

顶部“返回员工资料”、员工名、“新合同”；合同信息块顶部放状态与停用按钮，下载紧邻附件摘要但保持靠上。右栏下部固定一定可读高度的历史小表，startsOn DESC/contractId DESC，展示编号、起止、派生状态。上部可滚动，窄视口横向滚动保留人员表，不用第三栏或额外合同弹窗。

进入时优先生效中记录；否则最早将生效记录（startsOn ASC,id ASC），否则按最新 startsOn/id 历史；全部未停用/已停用记录都可选，选中行明确高亮。历史分页时不只根据首屏猜当前合同：controller 需要读取 A 详情/列表结果中的全局默认选择标识，A 应在列表元信息提供 defaultContractId；若目标不在当前页，按该id加载详情。点历史只改变 selectedContractId；下载、停用均以实际选中id执行。列表为空显示“暂无合同”，失败显示重试，不把两者合并。

资料与合同切换保留选中员工及左表 query、滚动和筛选；切员工时合同 controller 递增代数并清空旧员工可操作状态，旧请求不串入新目标。有新建草稿切人/返回前沿用人员改版的保存/放弃/取消确认，不静默丢弃。

### D3. 新建与上传状态机

新合同在同一右栏上部替换展示内容，历史表保留。字段：contractNo（必填64码点）、termType（FIXED/INDEFINITE）、signedOn、startsOn、endsOn。日期用 DATE 选择器；FIXED endsOn必填且≥startsOn，INDEFINITE不提交endsOn。所有限长输入在点击提交前静态校验并就近提示，不发非法创建请求。

附件状态仅为 UI 状态：empty→selected→uploading→uploaded 或 failed；按实际选取文件检查PDF扩展/声明与20MiB，真实内容由 A 再校验。调用上传 endpoint 成功返回receipt才进入uploaded；显示文件名、大小、可重新选择。上传失败保留字段和选中文件供重试，未成功期间提交disabled；换文件立刻作废旧receipt和上传代数。过期按服务端expiresAt显示重传提示；时钟只能预先改善提示，最终信任后端验签。

点击提交同时确认字段、文件状态及当前员工指纹，POST一次；处理中防重，成功加载新合同并刷新历史和到期提醒。400定位字段，409显示重叠并刷新历史但保留草稿；过期receipt要求重传。连接中断/结果不明时保留同receipt，先用同请求幂等重试核对，不产生第二个对象或合同。失败不能把文件状态假装成功，成功不能再改已提交事实。

### D4. 停用、下载和提醒

停用提供小型确认：“停用后不可恢复，合同与附件保留”；成功将选中合同改为已停用并刷新数据。未生效/已到期合同也可按A资格停用；已停用不显示恢复或再次停用动作。

下载走带当前认证的生成客户端附件方法，使用A返回的规范attachmentName（合同编号安全化加.pdf）和原PDF内容；以所选历史id绑定请求，不拼OSS地址、不缓存签名URL。失权立即清合同内容和到期数据，保留人员基础页。没有合同权限时不创建合同repository请求，也不在基础人员响应中读取合同字段。

人员页本批结果确定后收集不超过100个可见id，一次调用 reminder query；后续分页只对新一批id查询，条件/会话变化取消旧代数。返回0–30天即在该员工姓名下方显示“合同将在X天后到期”，0天仍使用同一文案；无结果不提示。失败独立提示“合同到期信息暂不可用”及重试，不阻塞人员表或伪装无到期。停用/创建成功失效对应缓存；读取业务日变化按服务器asOfDate刷新，不启动逐行定时器或持久daysRemaining。

### D5. 验证落点

`test/admin/personnel/employee_contract_pane_test.dart` 覆盖原位切换/选择/全部状态；`employee_contract_form_test.dart` 覆盖64/65码点、空值、DATE、PDF大小与上传状态；`employee_contract_reminder_test.dart` 覆盖31/30/1/0/负值、批量请求、分页/失败、非管理员零请求；`test/api_admin/personnel/backend_employee_contract_repository_test.dart` 验证A契约及下载；真实Web用员工切换、上传失败、过期receipt、日期冲突、历史下载、停用后提醒消失完整走一遍，不以示例HTML代替Flutter验收。

## Risks / Trade-offs

- defaultContractId 需要 A 提供全局选择结果，不能在只拿到历史第一页时漏掉真正生效中合同；该元信息属于查询派生，不落库。
- 上传与员工切换竞争必须按userId+文件代数丢弃响应，不能只判断页面mounted。
- 修改同一 frontend SPEC 时本 change 仅添加合同需求，先合入两栏 change，避免覆盖其MODIFIED要求。
