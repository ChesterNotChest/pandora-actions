<!-- audit fixture：跨模块验收脚本的离线样例，不是业务规格，不参与产品实现。 -->

# frontend--field-profile Specification（fixture）

## Purpose

用于共享前端页面分段归属（user 段 / task 段）的关联区解析样例。

## Requirements

### Requirement: 个人页面展示热力图

个人页面 SHALL 展示热力图区域。

#### Scenario: 查看个人页面

- **WHEN** 用户打开个人页面
- **THEN** 页面显示热力图

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 用户 | Story | [100006 个人页面展示热力图](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/workitem/detail/100006) | 个人页面展示热力图（用户段） |
| 任务 | Story | [200003 个人页面展示任务热力图](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/workitem/detail/200003) | 个人页面展示热力图（任务段） |