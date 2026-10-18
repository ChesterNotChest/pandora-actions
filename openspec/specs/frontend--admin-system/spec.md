# frontend--admin-system Specification

## Purpose

管理端现有 /system 系统信息页：列出运行平台、构建模式与渲染器信息，并可返回首页。本规格记录已有页面代码行为，不扩展业务需求。

## Scope

- 规格类型：单页面。
- 对应对象：管理端系统信息页。
- 实现状态：现有代码已实现；本次未运行应用。

本规格的视觉呈现 SHALL 采用 `standard--frontend-visual-style` 定义的色彩角色、文字层级、尺寸档位、图标系列及组件状态；本规格负责页面内容、业务动作与页面布局，公共视觉定义由该标准集中维护。

## Requirements

### Requirement: 展示既有运行时信息
系统信息页 SHALL 展示运行平台、构建模式和渲染器信息。

#### Scenario: 查看系统信息
- **WHEN** 用户进入管理端系统信息页
- **THEN** 页面列出运行平台、构建模式和渲染器信息

### Requirement: 返回管理端首页
系统信息页 SHALL 提供返回管理端首页的入口。

#### Scenario: 返回首页
- **WHEN** 用户点击系统信息页的返回按钮
- **THEN** 返回管理端首页

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 公共能力 | Epic | [71163317 公共基础与工程规范](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317) | 展示既有运行时信息、返回管理端首页 |
| 公共能力 | Feature | [71163437 员工端导航与管理端外壳](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163437) | 展示既有运行时信息、返回管理端首页 |
| 公共能力 | Story | [71163442 管理端系统信息页](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163442) | 展示既有运行时信息、返回管理端首页 |
