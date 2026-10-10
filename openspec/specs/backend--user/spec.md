# backend--user Specification

## Purpose

定义用户这一张实体表的身份与个人信息、职位枚举和联系信息，以及人员录入、变更和离职时的服务端约束。部门与团队归属由两张独立关联表表达，本规格作为这些关系与报告持有者的用户事实来源。

## Requirements

### Requirement: 用户记录职位联系信息与个人信息
系统 SHALL 持久化用户，一条用户记录 SHALL 包含用户 id、姓名、年龄、职位名、电话号码与 MBTI。本轮后端 SHALL 不保留职称字段及职称枚举；职位名仍用于权限判定。部门与团队归属 SHALL 分别引用 `backend--user-department`、`backend--user-team`，SHALL NOT 以单值部门 id限制多对多归属。

#### Scenario: 用户的字段
- **WHEN** 一名用户被创建
- **THEN** 可记录其标识、姓名、年龄、职位名、电话号码与 MBTI，不录入职称

#### Scenario: 归属通过关系表表达
- **WHEN** 同一用户归属多个部门或多个团队
- **THEN** 由对应关系表表达这些归属，不覆盖为单个部门或团队

### Requirement: 职位集合与分层

系统 SHALL 使用固定的职位集合：管理员、创始人、部门老总、团队长、员工。职位之间的层级 SHALL 为：管理员与创始人同级，二者高于部门老总，部门老总高于团队长，团队长高于员工。

#### Scenario: 职位取值
- **WHEN** 创建或查看一名用户
- **THEN** 其职位为管理员、创始人、部门老总、团队长、员工其中之一

#### Scenario: 层级比较
- **WHEN** 判定两个职位的上下级关系
- **THEN** 依「管理员 = 创始人 > 部门老总 > 团队长 > 员工」得出结论

#### Scenario: 管理员与创始人仍是两个取值
- **WHEN** 检查职位名的取值集合
- **THEN** 管理员与创始人是两个独立取值，不合并

> 二者在分层中同级，但**不合并为一个取值** —— 需求方给出的理由是「权限实体分配切实存在差异」；等号的语义服务的是「下属与自己」这件事，即两者在判定上下级时同级，而不是它们是同一个东西。


### Requirement: 人员增删仅限管理员
人员的添加与删除 SHALL 只由具备管理员角色的人员执行，SHALL NOT 允许其余角色执行。

#### Scenario: 管理员增删人员
- **WHEN** 管理员添加或删除一名人员
- **THEN** 系统执行该操作

#### Scenario: 非管理员增删人员
- **WHEN** 非管理员角色的用户尝试添加或删除人员
- **THEN** 系统拦截该操作

### Requirement: 完整的人员生命周期
人员管理 SHALL 覆盖完整的人员生命周期，SHALL NOT 只提供一个示意性的添加按钮。

「离职」SHALL 以 `DISABLED` 表达，SHALL NOT 从存储中移除该人员的记录。

> 需求材料自述没有对公司的运作（人员录入、人员离职等）作过说明，并反问是否只需一个示意按钮。答复选了完整生命周期，同时把「离职」的语义定在 `DISABLED` 上。

#### Scenario: 覆盖完整生命周期
- **WHEN** 检查人员管理提供的能力
- **THEN** 覆盖人员的录入、变更与离职，不只是一个添加按钮

#### Scenario: 离职不删除记录
- **WHEN** 一名人员离职
- **THEN** 其记录被标记为 `DISABLED` 并保留

### Requirement: 用户读写采用用户资源权限
用户模块 SHALL 按 `backend--role-permission` 中 `user` 资源的 `view`、`edit` 配置判定查看与修改；人员新增和离职 SHALL 同时满足本规格的管理员限制。修改个人信息 SHALL NOT 改写部门或团队关系，归属变更由对应关系模块负责。

#### Scenario: 非管理员修改他人资料
- **WHEN** 非管理员用户请求修改另一名用户的个人信息
- **THEN** 按用户增改的「自己」准则拦截，目标用户资料保持不变

#### Scenario: 查看他人资料
- **WHEN** 任一职位用户查看另一名用户的资料
- **THEN** 按用户查看的「完全放行」准则放行

#### Scenario: 个人信息变更不覆盖归属
- **WHEN** 修改一名用户的姓名、年龄或 MBTI
- **THEN** 已有部门和团队关系保持不变

### Requirement: 电话号码属于用户基础信息
用户模块 SHALL 支持在人员录入和资料变更时保存并读取电话号码，SHALL 以文本保持号码内容，不以整数转换丢失前导零或国际区号。电话的读写 SHALL 遵守用户资源权限；电话 SHALL NOT 因被录入而自动成为登录名。

#### Scenario: 保存带区号的号码
- **WHEN** 有权限的操作者录入带国际区号或前导零的电话号码
- **THEN** 保存并读取原号码，不进行整数转换，不自动改写登录凭据

### Requirement: 用户可修改自己的密码
后端 SHALL 为经认证的用户提供修改本人密码的能力，且 SHALL 核验当前身份与目标账号一致。新密码 SHALL NOT 以明文持久化或出现在资料读取响应中；失败 SHALL 不改变有效密码。凭据形式、验证方式及改密后的会话处理 SHALL 按 Q-42 确认后的合同实现。

#### Scenario: 本人改密
- **WHEN** 已认证用户通过身份校验并成功修改本人密码
- **THEN** 后续密码登录接受新密码，不再接受旧密码，响应不返回密码内容

#### Scenario: 更改他人密码
- **WHEN** 用户通过本人改密能力指定另一个账号
- **THEN** 拒绝该请求，不以一般资料修改权限代替密码身份校验

### Requirement: 退出登录使当前会话失效
后端 SHALL 支持用户退出当前登录会话。退出成功后该会话凭据 SHALL 不再允许访问需认证的资源；重复退出同一会话 SHALL 不重新启用它。凭据与会话的具体存储机制 SHALL 继续由 Q-42 确认。

#### Scenario: 退出后复用原凭据
- **WHEN** 用户成功退出并再次使用该会话的凭据请求业务资源
- **THEN** 拒绝认证访问，不以客户端清除页面作为唯一退出效果

### Requirement: 首次登录与后续登录使用同一权限来源
后端 SHALL 在第一次成功登录时依据持久化用户的职位和有效权限配置提供权限事实。每次受保护操作 SHALL 执行服务端授权，SHALL NOT 将首次登录视为默认管理员或完全放行，也 SHALL NOT 依赖前端按钮状态决定权限。

#### Scenario: 员工首次登录
- **WHEN** 一名员工首次登录并尝试修改目标内容
- **THEN** 按员工对应目标增改的拦截配置拒绝，不因第一次登录放行

#### Scenario: 伪造客户端职位
- **WHEN** 员工在请求中声称自己是管理员
- **THEN** 仍使用经过认证并由用户模块确认的职位，不采用客户端声明

## 边界与依赖

Q-42 的登录、凭据及管理员引导方式仍在 `QUESTIONS.md`，本次只确认改密、退出和首次登录授权行为，不把用户名、口令或令牌追加为确认字段。除电话号码外，新增基础信息的具体字段范围见 Q-63；不擅自追加身份证、地址等字段。职位层级按本规格用于权限上下级判定，见 `backend--role-permission`。逻辑删除和多公司预留仍引用 `backend--data-model-common` 的全局约定。

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 用户 | Epic | [71163316 用户业务表模块](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163316) | 用户记录职位联系信息与个人信息、职位集合与分层、人员增删仅限管理员、完整的人员生命周期、用户读写采用用户资源权限、电话号码属于用户基础信息、用户可修改自己的密码、退出登录使当前会话失效、首次登录与后续登录使用同一权限来源 |
| 用户 | Feature | [71163319 人员身份与个人信息](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163319) | 用户记录职位联系信息与个人信息、职位集合与分层、人员增删仅限管理员、完整的人员生命周期、用户读写采用用户资源权限、电话号码属于用户基础信息 |
| 用户 | Story | [71163322 管理员录入与变更人员](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163322) | 用户记录职位联系信息与个人信息、人员增删仅限管理员、完整的人员生命周期 |
| 用户 | Story | [71163328 查看人员资料](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163328) | 用户记录职位联系信息与个人信息、用户读写采用用户资源权限 |
| 用户 | Story | [71163331 电话号码按文本保存读取](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163331) | 电话号码属于用户基础信息 |
| 用户 | Story | [71163334 职位取值与层级事实](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163334) | 职位集合与分层 |
| 用户 | Feature | [71163337 个人资料与本人操作](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163337) | 用户读写采用用户资源权限、用户可修改自己的密码 |
| 用户 | Story | [71163339 陈列并修改个人信息](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163339) | 用户读写采用用户资源权限 |
| 用户 | Story | [71163345 本人修改密码](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163345) | 用户可修改自己的密码 |
| 用户 | Feature | [71163349 登录会话与退出](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163349) | 退出登录使当前会话失效、首次登录与后续登录使用同一权限来源 |
| 用户 | Story | [71163352 退出登录与会话失效](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163352) | 退出登录使当前会话失效 |
| 用户 | Story | [71163354 首次登录与后续登录使用同一权限来源](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163354) | 首次登录与后续登录使用同一权限来源 |
