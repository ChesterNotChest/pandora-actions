# backend--department Specification

## Purpose

定义部门这一张实体表的标识、名称和负责人，以及创始人建立部门并任命负责人的行为。部门成员归属交由独立用户—部门关系表表达，部门访问规则引用职位—权限实体配置，不增加未确认的创建者事实。

## ADDED Requirements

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

## 边界与依赖

成员归属见 `backend--user-department`，组织树呈现仍见 `personnel-management`。本表遵循 `data-model` 的全局逻辑删除要求。Q-46 的 `crt:edit:dept` 缺少创建者事实仍未决，不新增创建者列，也不把负责人等同于创建者。
