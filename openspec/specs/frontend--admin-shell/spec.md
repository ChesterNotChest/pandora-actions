# frontend--admin-shell Specification

## Purpose

管理端跨页面共用的左侧导航与右侧工作区，导航按业务闭环组织，并提供目标管理页入口、保留既有公司十大任务入口；登录时仅允许管理员、创始人和部门老总通过后端职位准入，团队长与员工不能进入。原布局、导航分组及具体业务操作权限保持不变。

## Requirements

### Requirement: 管理端采用左侧导航加右侧工作区
管理端 SHALL 采用左侧导航栏、右侧工作区的布局。

#### Scenario: 布局
- **WHEN** 进入管理端的任一页面
- **THEN** 左侧是导航栏，右侧是工作区

### Requirement: 导航按业务闭环组织
导航项 SHALL 按业务闭环组织。

具体如何划分闭环，需求方给出的措辞是「按闭环来组织即可」，即此处留给实现决定，不预先规定每一组包含哪些页面。

#### Scenario: 导航按闭环分组
- **WHEN** 检查左侧导航的分组
- **THEN** 各分组对应一条业务闭环，而不是按页面类型罗列

### Requirement: 管理端导航提供目标管理入口
管理端导航 SHALL 提供进入目标管理页的入口，并 SHALL 保留既有「公司十大任务」入口不变。归档目标页 SHALL 由目标管理页进入，SHALL NOT 因此新增、替换或删除既有导航项。本要求 SHALL NOT 改动导航按业务闭环分组的既有规则，也不因新增入口扩大任何职位的业务操作权限。

#### Scenario: 目标管理入口可达
- **WHEN** 有查看权限的用户查看管理端导航
- **THEN** 存在可进入目标管理页的入口

#### Scenario: 公司十大任务入口保留
- **WHEN** 目标管理入口加入管理端导航
- **THEN** 既有「公司十大任务」入口仍在，未被删除或改成目标

#### Scenario: 不扩大操作权限
- **WHEN** 用户经导航进入目标管理页
- **THEN** 页面内各项操作仍按 `backend--goal` 与职位权限矩阵判定，不因入口可达而放行

### Requirement: 管理端登录须具备职位准入资格
管理端 SHALL 仅允许管理员、创始人、部门老总在通过既有凭据校验及后端准入校验后成功登录。团队长和员工 SHALL NOT 因凭据正确而进入管理端工作区；前端 SHALL 提示无管理端登录资格，不把拒绝结果视为成功。

前端 SHALL 使用后端的管理端登录准入结果，SHALL NOT 只靠隐藏导航或按钮实现限制。原布局、导航、员工端登录和资源操作权限要求保持不变。本次不要求处理登录后职位降级。

#### Scenario: 允许的职位
- **WHEN** 管理员、创始人或部门老总通过既有登录校验及管理端准入
- **THEN** 可成功进入管理端，继续按原布局和导航使用

#### Scenario: 拒绝团队长和员工
- **WHEN** 团队长或员工用正确凭据尝试登录管理端
- **THEN** 不进入管理端工作区，并提示没有管理端登录资格

#### Scenario: 准入不扩大业务权限
- **WHEN** 具备准入资格的用户登录管理端
- **THEN** 各项业务操作仍按已有权限规则判定，不因登录成功获得全部操作权限

## 边界与依赖

本规格承载管理端的准入、布局与跨页面导航，不承载各业务页面的内容。职位准入与资源操作判定引用 `backend--role-permission`；目标管理页与归档目标页的页面行为分别见 `frontend--admin-goal`、`frontend--admin-goal-archive`，本规格只负责入口。员工端登录与导航不受本规格约束；新增入口不改变任何职位的业务操作权限。

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 职位-权限实体关系 | Epic | [71163315 职位—权限实体关系业务表模块](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163315) | 管理端登录须具备职位准入资格（职位-权限实体关系 段） |
| 职位-权限实体关系 | Feature | [71163343 审核资格与准入边界](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163343) | 管理端登录须具备职位准入资格 |
| 职位-权限实体关系 | Story | [71163351 管理端登录职位准入校验与准入结果呈现](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163351) | 管理端登录须具备职位准入资格 |
| 公共能力 | Epic | [71163317 公共能力模块（非业务表）](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317) | 管理端采用左侧导航加右侧工作区、导航按业务闭环组织、管理端导航提供目标管理入口（公共能力 段） |
| 公共能力 | Feature | [71163437 员工端导航与管理端外壳](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163437) | 管理端采用左侧导航加右侧工作区、导航按业务闭环组织 |
| 公共能力 | Story | [71163440 管理端左导航右工作区与闭环分组](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163440) | 管理端采用左侧导航加右侧工作区、导航按业务闭环组织 |

> 本轮新增要求「管理端导航提供目标管理入口」尚无对应的 Feature 或 Story 需求项，当前只记入 Epic 覆盖范围并标注**尚未录入**；其条目与层级由父代理统一录入，本规格不新造需求 ID 或 URL。既有 71163317、71163437、71163440、71163343、71163351 链接继续复用，覆盖范围文字已随正文同步。目标页与归档页的页面行为分别见 `frontend--admin-goal`、`frontend--admin-goal-archive`。
