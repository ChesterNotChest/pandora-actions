# Tasks

## 1. 端口与右栏接入

- [x] 1.1 人员双栏及A契约就绪后新增 employee_contract models/repository/controller/API适配和单个pane，依赖工厂注入；验证 frontend--admin-personnel / 劳动合同在员工右栏原位管理 / 权限与空失败分开，非管理员合同零请求。
- [x] 1.2 在员工详情顶部接管理合同和返回资料，保持左栏query/员工/滚动，使用后端全局defaultContractId且历史分页不误选；验证 frontend--admin-personnel / 劳动合同在员工右栏原位管理 / 合同与资料原位切换。
- [x] 1.3 在 backend_employee_contract_repository_test 直接使用生成客户端替身验证员工id/page/size、defaultContractId、attachmentName及下载失败映射；对应 frontend--admin-personnel / 默认合同跨页及规范文件名 / 跨页默认与历史下载名，不以Widget测试代替适配验证。

## 2. 新合同与上传状态

- [x] 2.1 实现右栏上部新建、下部历史表，64码点和必填DATE/期限静态校验；验证 frontend--admin-personnel / 完整表单与附件成功后提交 / 静态校验和上传门槛，运行 employee_contract_form_test。
- [x] 2.2 实现真实上传empty/selected/uploading/uploaded/failed及receipt时效，PDF20MiB前置校验和文件/员工请求代数；验证 frontend--admin-personnel / 完整表单与附件成功后提交 / 上传失败替换与迟到。
- [x] 2.3 实现创建防重、服务器字段/重叠/过期/未知提交错误分流，保留草稿及同receipt核对；验证 frontend--admin-personnel / 完整表单与附件成功后提交 / 并发冲突和凭据过期，失败不得伪装上传成功。

## 3. 历史、停用与下载

- [x] 3.1 实现开始日期倒序历史小表、所选id绑定上方详情/附件；验证 frontend--admin-personnel / 停用下载和列表到期提示 / 下载按所选历史合同，运行 employee_contract_pane_test及API适配测试。
- [x] 3.2 把停用和下载动作放上方，停用确认不可恢复，成功刷新合同/历史/对应提醒；验证 frontend--admin-personnel / 停用下载和列表到期提示 / 到期边界与停用刷新，已停用不出现恢复动作。
- [x] 3.3 以服务端defaultContractId与attachmentName为唯一来源补跨页历史流程；验证 frontend--admin-personnel / 默认合同跨页及规范文件名 / 跨页默认与历史下载名，默认记录在第二页也可读，切历史后的下载参数与显示名称同id。

## 4. 批量提醒与联调验收

- [x] 4.1 对人员表本批id一次查询提醒，条件/分页/会话变化取消旧响应，31天及无结果不提示，失败独立可重试；按D4在提醒测试覆盖0/1/30/31/负值和非管理员零请求。
- [ ] 4.2 以真实A接口走选员工、上传、创建、冲突、历史下载、停用、提醒刷新和切人草稿流程，核对test-plan断言；运行人员及合同Flutter/适配回归，提供窄屏、2倍字级和状态截图，APP无新增合同字段/入口/请求。
- [x] 4.3 按 frontend--admin-personnel / 停用下载和列表到期提示 / 批量提醒失败与分页更新，在 employee_contract_reminder_test 覆盖每批一次去重id请求、31/负值不提示、失败可重试、切页迟到丢弃、非管理员零请求和创建/停用后失效。

## Workflow follow-up

- 实施完成后运行官方 verify，核对真实断言并维护主规格对应的 Anvil test-plan，再同步和归档；计划交付不勾选实施工作。
- 界面分工提交实际截图供用户审核，审核通过后提交；按可审查阶段分批提交。
- Requirement、Scenario、设计或测试映射需要变化时，先更新所属计划并重新独立审查，不弱化测试匹配实现。
