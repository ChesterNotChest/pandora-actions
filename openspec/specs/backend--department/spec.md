# backend--department Specification

## Purpose

定义部门这一张实体表的标识、名称和负责人，以及创始人建立部门并任命负责人的行为。部门成员归属交由独立用户—部门关系表表达，部门访问规则引用职位—权限实体配置，以负责人作为部门修改的直接关联事实。

## Requirements

### Requirement: 部门记录标识名称与负责人
系统 SHALL 持久化部门，每条部门记录 SHALL 包含部门 id、部门名与部门负责人 id。部门负责人 id SHALL 对应一名用户。

#### Scenario: 部门有负责人
- **WHEN** 一个部门被创立
- **THEN** 该部门记录中包含其标识、名称与负责人

#### Scenario: 负责人引用有效用户
- **WHEN** 创建或修改部门时指定的负责人用户不存在
- **THEN** 拒绝写入并报告该用户不存在，已有部门记录不被修改

### Requirement: 创始人创立部门并任命负责人
创始人 SHALL 能创立部门并任命部门负责人；部门操作的访问判定 SHALL 引用 `backend--role-permission` 中的部门配置。

#### Scenario: 创始人创立部门
- **WHEN** 创始人创立一个部门并任命该部门负责人
- **THEN** 该部门存在，且被任命者成为该部门负责人

### Requirement: 部门老总只能修改自己负责的部门
部门创建 SHALL 由管理员或创始人执行，部门老总 SHALL NOT 创建部门。部门老总 SHALL 能修改自己负责的部门，其 `crt:edit:dept` SHALL 按部门负责人 id 判定，不要求部门具有创建者字段。将部门「增改」合为 `edit` 的配置 SHALL NOT 取消创建与修改的操作边界。

#### Scenario: 上级委派
- **WHEN** 部门老总尝试创建部门
- **THEN** 系统拦截，部门须由管理员或创始人建立并委派负责人

#### Scenario: 老总修改本部门
- **WHEN** 部门老总修改自己负责的部门
- **THEN** 系统放行修改

#### Scenario: 老总修改其他部门
- **WHEN** 部门老总尝试修改其他负责人所负责的部门
- **THEN** 系统拦截

## 边界与依赖

成员归属见 `backend--user-department`，组织树呈现仍见 `frontend--admin-organization`。本表遵循 `backend--data-model-common` 的全局逻辑删除要求。权限配置见 `backend--role-permission`，不增加创建者列。

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 部门 | Epic | [71163523 部门业务表模块](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163523) | 部门记录标识名称与负责人、创始人创立部门并任命负责人、部门老总只能修改自己负责的部门 |
| 部门 | Feature | [71163526 部门记录与负责人事实](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163526) | 部门记录标识名称与负责人 |
| 部门 | Story | [71163529 部门记录标识名称与负责人](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163529) | 部门记录标识名称与负责人 |
| 部门 | Feature | [71163532 创立、任命与操作边界](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163532) | 创始人创立部门并任命负责人、部门老总只能修改自己负责的部门 |
| 部门 | Story | [71163535 管理员或创始人创立部门并任命负责人](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163535) | 创始人创立部门并任命负责人、部门老总只能修改自己负责的部门 |
| 部门 | Story | [71163539 部门老总仅修改自己负责的部门](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163539) | 部门老总只能修改自己负责的部门 |
