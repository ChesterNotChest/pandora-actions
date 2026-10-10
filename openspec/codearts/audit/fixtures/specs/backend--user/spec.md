<!-- audit fixture：跨模块验收脚本的离线样例，不是业务规格，不参与产品实现。 -->

# backend--user Specification（fixture）

## Purpose

用于 `openspec/codearts/audit/test_remote_stage.py` 的关联区解析样例。

## Requirements

### Requirement: 人员身份与生命周期

系统 SHALL 以人员实体承载身份与生命周期状态。

#### Scenario: 录入人员

- **WHEN** 管理员录入人员
- **THEN** 人员记录被创建

### Requirement: 人员增删仅限管理员

系统 SHALL 只允许管理员增删人员记录。

#### Scenario: 非管理员增删

- **WHEN** 非管理员尝试增删人员
- **THEN** 操作被拒绝

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 用户 | Epic | [100001 用户业务表模块](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/workitem/detail/100001) | 本规格整体范围 |
| 用户 | Feature | [100002 人员身份与生命周期](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/workitem/detail/100002) | 人员身份与生命周期 |
| 用户 | Story | [100003 管理员录入人员](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/workitem/detail/100003) | 人员身份与生命周期 |
| 用户 | Story | [100004 人员名单仅管理员可增删](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/workitem/detail/100004) | 人员增删仅限管理员 |