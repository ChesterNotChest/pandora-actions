# Tasks

## 1. 服务端表格查询

- [x] 1.1 按 design D3 新增 UserTableQuery 具体查询仓储，扩展 UserDtos/UserController/UserService/UserOperations 列表参数并保持旧重载默认；用 UserTableQueryMysqlTest 验证 backend--user / 人员表格查询支持列筛选排序 / 组合过滤与稳定分页、白名单与字面筛选。
- [x] 1.2 实现列文本上限、statuses与status互斥及无新参默认，统一 items/count 谓词并补 userId 稳定补序；运行 backend--user / 人员列表支持内容关键词搜索 和 人员列表状态 ALL 使用统一查询 的原场景回归，导出契约与生成客户端。

## 2. 左侧人员表

- [x] 2.1 扩展 PersonnelQuery/controller/repository适配的完整指纹、copyWith和分页失效；实现五列表头的独立筛选和三态单列排序，验证 frontend--admin-personnel / 表头排序与多列筛选共同作用 / 多个筛选驻留、筛选空结果失败和字面字符。
- [x] 2.2 重排 PersonnelRootSection 为单行常驻用户条，根用户下方轻搜索与加号同行；移除旧toolbar卡片、MBTI列与查看按钮，整行/键盘选择右栏；验证 frontend--admin-personnel / 人员管理以列表形式呈现 / 列表形态，以及 人员表单登记身份证号邮箱与生日 / 列表不出现身份证号。
- [x] 2.3 落实根人员单行横滚、轻搜索/加号同行及静态查询上限；验证 frontend--admin-personnel / 表顶常驻行与轻搜索布局 / 常驻同行和旧区块清退、查询输入上限不请求，覆盖1200/960/800与2倍字级，并断言非法筛选API零调用。
- [x] 2.4 按 frontend--admin-personnel / 表头排序与多列筛选共同作用 / 每列排序循环和组合过滤，逐列参数化姓名、职位、登录名、电话、状态的筛选与ASC/DESC/默认循环；断言同列OR、跨列AND、其它条件保留及回首批，运行 personnel_table_query_test。

## 3. 右侧原位资料

- [x] 3.1 将 personnel_detail_dialog 真实资料和动作整体搬到 personnel_detail_pane，删除详情浮层API、while与openingDetail；仅新建保留原form/credential/confirm子流程，验证 frontend--admin-personnel / 详情选择与跳转生命周期分离 / 三种返回后继续选人。
- [x] 3.2 顶部集中人事/密码/资料动作；在原位置切换有权字段输入，静态校验、保存/取消、证件推导生日和只读角色/组织保持；验证 frontend--admin-personnel / 上方动作与原字段编辑 / 资料原位切换与取消、输入边界不请求且动作靠上，运行 personnel_inline_edit_test。
- [x] 3.3 实现草稿切人/离页确认及目标/会话代数，保留 selectedUserId和左栏状态；验证 frontend--admin-personnel / 人员页按用户上下文进入并刷新 的原有两场景，并补迟到响应不覆盖新员工测试。

## 4. 路由与回归

- [x] 4.1 调整 admin_page_bindings 的组织导航，不让跨路由Future持详情锁；真实production bindings覆盖显式返回、侧栏返回、浏览器历史返回后再点同人/异人，扩展 admin_membership_router_flow_test，并以 personnel_browser_history_test.py 运行原生浏览器返回验收。
- [x] 4.2 实现双栏最小宽度与各自滚动，实际1200/960/800宽及2倍字级检查顶部操作、键盘与根用户行；验证 frontend--admin-personnel / 详情选择与跳转生命周期分离 / 窄视口键盘与凭据保持。
- [x] 4.3 运行现有人员字段/重复身份证/新建/离职复职/密码重置及组织维护测试，保留已有权限断言；核对本change全部test-plan映射后勾选，并交付Flutter界面截图。

## 5. 用户本轮追加：准备时隐藏左侧栏目

- [x] 5.1 复用 preparation 状态门控整个管理外壳，完成前不构建导航；覆盖成功、失败重试和未知深链，完成后保留目标，运行 admin_workspace_gate_test。

## 6. 用户 2026-12-01 标注图追加调整

- [x] 6.1 按 frontend--admin-personnel / 人员面板留白与动作间距 / 根人员与双栏内容对齐 调整白色标签及卡内边距；回归人员、组织跳转及原位编辑测试，更新本机人员页供用户审核。
- [x] 6.2 按 frontend--admin-home / 绿墙及范围展示尺寸 / 绿墙与范围在卡内展示 调整日格、范围卡与字号；运行 admin_home_page_test 和 journal_wall_test，保留桌面高度及窄屏可读性。
- [x] 6.3 按 frontend--admin-operation-audit / 紧凑单行筛选和日志记录 / 筛选与日志行压缩展示 调整九项单行、姓名职位、目标触发标签及行高；运行 admin_audit_responsive_layout_test 和现有日志交互回归。
- [x] 6.4 按 frontend--admin-organization / 组织分区底色标识 / 组织各分区可辨识 和 frontend--admin-shell / 紧凑管理页面标题 / 标题区域压缩 调整底色与标题区域；运行组织、外壳测试。
- [x] 6.5 构建并更新本机验收前端，实际浏览器核对四页及窄屏、筛选和详情展开，交付原地址等待用户审核；按用户后续授权交付提交及推送。

- [x] 6.6 按 frontend--admin-operation-audit / 紧凑单行筛选和日志记录 / 不同目标长度的触发标记列左对齐 调整目标和标记列布局；运行 triggerTagsShareColumnAcrossDifferentTargetLengths 和既有日志回归，更新本机页面，交付本机审核。

- [x] 6.7 按本轮品牌与人员横线要求调整，回归外壳和人员交互并更新截图。
- [x] 6.8 按 frontend--admin-operation-audit / 已知日志动作的中文映射 / 现有动作码完整映射，补齐映射并以 allBackendActionCodesHaveFrontendLabels 对照服务端枚举核实。
- [x] 6.9 按 frontend--admin-operation-audit / 首屏分页与独立操作统计 的两个场景实施自适应size、准确总页数、跳转校验、独立统计及详情展示；运行 audit_viewport_paging_test 和日志回归，构建并更新本机页面，交付本机审核。

- [x] 6.10 按 frontend--admin-home / 首页绿墙内容填充卡片 / 宽屏绿墙随卡片放大 及 frontend--admin-operation-audit / 放大操作统计汇总卡 / 汇总卡扩大并对齐 修改两处展示；运行首页、刷新、操作统计及首屏分页回归，更新本机页面供用户审核。

## Workflow follow-up

- 实施完成后运行官方 verify，核对真实断言并维护主规格对应的 Anvil test-plan，再同步和归档；计划交付不勾选实施工作。
- 界面分工提交实际截图供用户审核，审核通过后提交；按可审查阶段分批提交。
- Requirement、Scenario、设计或测试映射需要变化时，先更新所属计划并重新独立审查，不弱化测试匹配实现。

用户后续明确授权将当前本机审核版本提交、推送并更新 PR #110；本轮不修改 review.md，不执行 OpenSpec 归档，PR 继续保留 Draft 供后续容器审核。
