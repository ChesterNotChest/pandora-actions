# backend--goal Specification

## Purpose

定义目标这一张实体表的五个业务字段及读取、编辑合同。管理端编辑的公司十大动向使用本表内容，目标模块负责存储与权限，条目如何组织展示及状态呈现交由使用方处理。

## Requirements

### Requirement: 目标记录原文创建者编辑时间和状态
系统 SHALL 独立持久化目标，每条目标 SHALL 包含目标 id、目标原文、创建者 id、最近编辑时间和目标状态。创建者 SHALL 对应存在的用户；目标状态 SHALL 作为记录字段保存，本轮 SHALL NOT 擅自套用任务状态或新增状态枚举。

#### Scenario: 目标内容可识别
- **WHEN** 读取一条目标
- **THEN** 返回其标识、原文、创建者、最近编辑时间和已保存状态

#### Scenario: 创建者不存在
- **WHEN** 创建目标所引用的用户不存在
- **THEN** 写入失败，不生成孤立目标

### Requirement: 目标编辑保留身份并记录时间
新建目标 SHALL 以经认证的操作者作为创建者，最近编辑时间 SHALL 由服务端在成功保存时记录。修改原文或状态 SHALL 保留目标 id及创建者，并更新最近编辑时间；写入失败 SHALL NOT 改变既有内容和编辑时间。

#### Scenario: 修改原文
- **WHEN** 有写权限的用户成功修改目标原文
- **THEN** 更新原文和最近编辑时间，目标标识及创建者保持不变

#### Scenario: 修改失败
- **WHEN** 目标写入被拒绝或未能提交
- **THEN** 原有内容、状态、创建者和最近编辑时间保持不变

### Requirement: 目标读写采用目标资源权限
目标模块 SHALL 引用 `backend--role-permission` 中 `goal` 的查看和增改配置。所有五种职位 SHALL 可查看；管理员与创始人 SHALL 可新增、修改或逻辑删除；部门老总、团队长和员工 SHALL 被拦截增改，SHALL NOT 因本人为创建者而获额外写权限。

#### Scenario: 普通员工读取
- **WHEN** 员工读取已有目标
- **THEN** 按完全放行的查看配置返回内容

#### Scenario: 创始人编辑
- **WHEN** 创始人编辑已有目标
- **THEN** 按目标增改的完全放行配置允许保存

#### Scenario: 老总编辑
- **WHEN** 部门老总请求修改目标
- **THEN** 按目标增改的拦截配置拒绝，记录保持不变

### Requirement: 公司十大动向使用目标记录
管理端编辑和公司十大动向的数据 SHALL 使用目标表。目标模块 SHALL 提供目标读取与受权限约束的写入，SHALL NOT 将这些内容保存为任务或另建相同内容的公告实体表。展示十条的选取、排布及状态表现不由本后端规格定义。

#### Scenario: 编辑大动向内容
- **WHEN** 管理员成功编辑公司十大动向对应的内容
- **THEN** 变动落在目标记录，任务表和任务—用户关系不被改写

## 边界与依赖

创建者身份引用 `backend--user`，读写准则引用 `backend--role-permission`，逻辑删除和多公司预留引用 `backend--data-model-common`。本轮不定义前端状态取值、展示数量限制或排序字段；也不将目标状态与任务审核状态共用。物理实体和仓储按 `backend--data-access` 的一表一文件约定拆分。

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 目标 | Epic | [71163304 目标业务表模块](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163304) | 目标记录原文创建者编辑时间和状态、目标编辑保留身份并记录时间、目标读写采用目标资源权限、公司十大动向使用目标记录 |
| 目标 | Feature | [71163305 目标记录与编辑合同](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163305) | 目标记录原文创建者编辑时间和状态、目标编辑保留身份并记录时间 |
| 目标 | Story | [71163306 持久化目标标识原文创建者时间与状态](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163306) | 目标记录原文创建者编辑时间和状态 |
| 目标 | Story | [71163307 新建与修改目标保留标识和创建者](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163307) | 目标编辑保留身份并记录时间 |
| 目标 | Feature | [71163308 目标读写权限](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163308) | 目标读写采用目标资源权限 |
| 目标 | Story | [71163309 目标读写按 goal 资源配置判定](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163309) | 目标读写采用目标资源权限 |
| 目标 | Feature | [71163311 公司十大动向的数据来源](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163311) | 公司十大动向使用目标记录 |
| 目标 | Story | [71163312 管理端公司十大动向落在目标记录](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163312) | 公司十大动向使用目标记录 |
