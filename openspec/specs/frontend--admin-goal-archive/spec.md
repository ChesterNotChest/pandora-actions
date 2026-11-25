# frontend--admin-goal-archive Specification

## Purpose

独立的管理端归档目标页：只读查看不再进行（已归档）的目标，供目标管理页进入。查询按目标查看权限放行，与编辑权限分开；本轮不提供恢复、编辑或删除。

## Scope

- 规格类型：单页面。
- 对应对象：管理端归档目标页。
- 实现状态：规格已确认；当前 master 未实现业务页面。

本规格的视觉呈现 SHALL 采用 `standard--frontend-visual-style` 定义的色彩角色、文字层级、尺寸档位、图标系列及组件状态；本规格负责页面内容、业务动作与页面布局，公共视觉定义由该标准集中维护。

## Requirements

### Requirement: 归档页只展示已归档目标
归档目标页 SHALL 只展示状态为「已归档」的目标，进行中目标 SHALL NOT 出现在本页。列表 SHALL 展示目标原文、创建者与最近编辑时间；列表为空 SHALL 呈现为空，SHALL NOT 用进行中目标或模拟数据填充。

#### Scenario: 只列已归档
- **WHEN** 存在进行中目标与已归档目标时进入归档页
- **THEN** 只列出已归档目标

#### Scenario: 空列表
- **WHEN** 尚无已归档目标时进入归档页
- **THEN** 列表为空，不展示进行中目标或模拟数据

### Requirement: 归档页只读且不提供恢复
归档目标页 SHALL NOT 提供编辑、删除或把目标恢复为进行中的动作。查看归档 SHALL NOT 授予或以任何方式隐含目标增改能力；恢复请求 SHALL 按 `backend--goal` 的不可逆归档合同返回 `STATE_CONFLICT`；本页 SHALL NOT 绕过该合同。

#### Scenario: 无编辑与恢复入口
- **WHEN** 检查归档目标页提供的动作
- **THEN** 不存在编辑、删除或恢复为进行中的入口

#### Scenario: 不绕过两态约束
- **WHEN** 通过本页发起目标状态改回进行中的请求
- **THEN** 被拒绝，已归档状态保持不变

### Requirement: 归档查询权限与编辑权限分开
归档页查询 SHALL 按 `backend--role-permission` 中 `goal` 的查看准则判定，SHALL NOT 以增改权限为前提；具备增改权限 SHALL NOT 成为查看归档的必要条件。页面进入仍受管理端准入约束，准入与查看 SHALL NOT 合成一项判定。查询失败 SHALL 可识别地反馈失败，SHALL NOT 显示过期或虚构的归档数据。

#### Scenario: 只有查看权限也能查看归档
- **WHEN** 只有目标查看放行的用户进入归档页
- **THEN** 按查看准则返回已归档目标，不要求其具备增改权限

#### Scenario: 查询失败不显示虚构数据
- **WHEN** 归档查询失败
- **THEN** 页面可识别地提示失败，不用缓存或推测数据充当结果

## 边界与依赖

目标记录、两态状态与展示配置见 `backend--goal`；读写与归档判定引用 `backend--role-permission` 的 `goal` 列；管理端准入与导航见 `frontend--admin-shell`；进入入口与未结束池见 `frontend--admin-goal`。本轮不新增恢复归档、目标详情页或其它未要求功能；员工主页仅按有效进行中配置展示目标。

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 目标 | Epic | [71163304 目标管理](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163304) | 归档页只展示已归档目标、归档页只读且不提供恢复、归档查询权限与编辑权限分开 |
| 目标 | Feature | [71163946 管理端目标展示配置与归档](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163946) | 归档页只展示已归档目标、归档页只读且不提供恢复、归档查询权限与编辑权限分开 |
| 目标 | Story | [71163954 归档目标只读页与查询权限分离](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163954) | 归档页只展示已归档目标、归档页只读且不提供恢复、归档查询权限与编辑权限分开 |
