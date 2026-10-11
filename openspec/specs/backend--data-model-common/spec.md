# backend--data-model-common Specification

## Purpose

全体实体共同适用的逻辑删除与多公司预留约束。单表字段、实体和关联关系已拆入对应表规格，本规格不代替任一表规格。

## Requirements

### Requirement: 所有实体只做逻辑删除
全系统所有实体表 SHALL 只允许**逻辑删除**（以 `DISABLED` 一类的标记表达），SHALL NOT 做物理删除。

数据访问层 SHALL NOT 提供针对实体表的物理删除能力。

> 需求方原话是「repo 层面不提供实体表的物理删除能力」。这是一条实现层约束：不是「不要调用删除」，而是**把删除能力从数据访问层拿掉**，使误用无从发生。

#### Scenario: 删除即标记
- **WHEN** 删除任一实体
- **THEN** 该实体被标记为已停用，记录仍在存储中

#### Scenario: 数据访问层无物理删除
- **WHEN** 检查数据访问层暴露的接口
- **THEN** 不存在针对实体表的物理删除方法

### Requirement: 数据模型预留多公司的余地
数据模型与接口 SHALL 为将来支持多公司预留余地，但当前 SHALL NOT 启用跨公司隔离，SHALL NOT 提供公司或租户的切换入口。

> 断言 6 定的是只服务单个公司，但需求方要求在数据模型与接口层面保留余地。预留的**具体形式**不在本条内规定 —— 见 `design.md`。

#### Scenario: 留有位置但不启用
- **WHEN** 审查数据模型与接口
- **THEN** 存在将来可用于区分租户的位置，但当前不启用隔离

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 公共能力 | Epic | [71163317 公共能力模块（非业务表）](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317) | 所有实体只做逻辑删除、数据模型预留多公司的余地 |
| 公共能力 | Feature | [71163320 服务端基础与公共数据约束](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163320) | 所有实体只做逻辑删除、数据模型预留多公司的余地 |
| 公共能力 | Story | [71163332 全体实体只做逻辑删除](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163332) | 所有实体只做逻辑删除 |
| 公共能力 | Story | [71163335 单公司前提与多公司预留](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163335) | 数据模型预留多公司的余地 |
