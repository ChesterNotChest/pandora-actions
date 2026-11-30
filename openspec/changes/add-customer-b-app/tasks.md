# Tasks

## 1. 客户端口与可达入口

- [x] 1.1 按 design D1/D2 新增 customer_models/repository/API适配及两个 controller，只使用A生成契约，保留可见分组缺失语义；编写 customer_api_repository_test，验证两种会员投影独立和无权错误。
- [ ] 1.2 在 FieldRoutes/实际路由装配和我的页增加客户入口及覆盖层，保留五栏；验证 frontend--field-profile / 我的页提供客户列表入口 / 客户入口与五栏保持，以及 frontend--field-navigation / 客户路由保留来源上下文 / 任务来源返回原位，运行 customer_navigation_test。

## 2. 客户列表及会员目录

- [x] 2.1 实现 field_customer_list_page 和分页/搜索/失败状态，显示客户类型，按真实身份提供动作；验证 frontend--field-customer-list / 客户列表与创始人动作 / 创始人与管理员看到不同集合、列表失败分页与搜索，运行 customer_list_page_test。
- [ ] 2.2 实现列表新建和会员子流程，使用 D3 逐字段上限与静态校验，确保非法不调用仓储；验证 frontend--field-customer-list / 会员目录子流程静态校验 / 边界输入不请求、草稿与权限变化，并运行 customer_forms_test。

## 3. 客户详情与管理分区

- [x] 3.1 实现 field_customer_detail_page 读态和创始人原位编辑，普通人不构建隐藏字段/动作；验证 frontend--field-customer-detail / 客户详情原位编辑且非创始人只读 / 原位编辑和只读身份，运行 customer_detail_page_test。
- [ ] 3.2 实现查询目标/会话代数、取消恢复、失权收束与任务来源返回；验证 frontend--field-customer-detail / 客户详情原位编辑且非创始人只读 / 失权和切换不串数据，用可控迟到响应测试。
- [x] 3.3 实现会员合同与五项授权分区，真实会员/人员选择、新增五项false、64码点与日期静态校验；验证 frontend--field-customer-detail / 会员合同与五项授权由创始人维护 / 两类会员可见性分开、授权录入边界。
- [ ] 3.4 按服务端分组分页元信息渲染普通人的只读权益/合同卡片，管理标签独立授权；验证 frontend--field-customer-detail / 普通人员可见会员投影不被管理入口隐藏 / 三种授权投影、管理与只读历史加载第二页，断言21条分页及切客户迟到结果。

## 4. 任务客户区

- [ ] 4.1 在现有 task_detail_body/controller 接独立客户区和候选，按 task edit 提供绑定/解绑，调用A专用接口而非任务编辑；验证 frontend--field-task-detail / 客户区查看与关系维护独立于审核 / 紧凑入口与立即生效，运行 task_customer_section_test。
- [ ] 4.2 补审核人无客户权、候选失权、重复点击、已完成/待验收/归档以及请求失败测试；验证 frontend--field-task-detail / 客户区查看与关系维护独立于审核 / 审核与客户资格分开，任务审核和评论不受客户区失败阻塞。
- [x] 4.3 在任务客户候选输入框落实128码点静态上限；验证 frontend--field-task-detail / 候选搜索静态校验 / 候选搜索上限，129码点不发请求，合法搜索仍按A分页。
- [ ] 4.4 实现候选下一页、total与失败保留；验证 frontend--field-task-detail / 客户区查看与关系维护独立于审核 / 候选分页和失败保留，21条以上候选、翻页失败/重试及改搜索丢弃旧页均由 task_customer_section_test 断言。

## 5. 联调与视觉验收

- [ ] 5.1 合入A后以真实契约走客户、会员、授权与任务绑定用例，核对所有test-plan定位/断言后勾映射；运行相关Flutter/API/导航回归。
  - 2026-11-30：已接入 dev 的生成客户端。Flutter 生产仓储通过隔离 Spring HTTP 和 MySQL 验证客户创建、查询、PATCH 清空字段、会员合同、五组字段授权投影与撤权，以及任务候选、关联和解绑。认证使用项目测试账号夹具。已通过 41 项 Flutter 回归。尚有计划中的组合场景映射待补齐。
- [x] 5.2 提供创始人/管理员/员工、窄屏/深浅主题、原位编辑与字段错误截图；对照已确认preview检查紧凑按钮与输入行为，完成正式实现核验。

## Workflow follow-up

- 实施完成后运行官方 verify，核对真实断言并维护主规格对应的 Anvil test-plan，再同步和归档；计划交付不勾选实施工作。
- 提供实际界面截图供用户审核，通过后按可审查阶段分批提交。
- Requirement、Scenario、设计或测试映射变化时，先更新计划并重新独立审查，不弱化测试匹配实现。
