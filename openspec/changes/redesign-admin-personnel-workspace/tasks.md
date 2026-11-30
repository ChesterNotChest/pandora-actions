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

## Workflow follow-up

- 实施完成后运行官方 verify，核对真实断言并维护主规格对应的 Anvil test-plan，再同步和归档；计划交付不勾选实施工作。
- 界面分工提交实际截图供用户审核，审核通过后提交；按可审查阶段分批提交。
- Requirement、Scenario、设计或测试映射需要变化时，先更新所属计划并重新独立审查，不弱化测试匹配实现。
