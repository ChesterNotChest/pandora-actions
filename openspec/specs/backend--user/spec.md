# backend--user Specification

## Purpose

定义用户这一张实体表的身份与个人信息、职位枚举和联系信息，以及人员录入、变更、离职与账号密码的服务端约束。部门与团队归属由两张独立关联表表达，本规格作为这些关系与报告持有者的用户事实来源。密码的存储侧转换落点见 `backend--data-access`，凭据校验、失败防护与会话撤销合同见 `backend--security`，本人改密与管理端重置的页面落点见 `frontend--field-profile`、`frontend--admin-personnel`。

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

### Requirement: 账号由具备管理权限的人员建立并自动生成初始密码
账号 SHALL 由具备管理权限的内部人员建立，SHALL NOT 提供本人自助注册。建立人员时初始密码 SHALL 由系统自动生成，SHALL NOT 由建立者在录入请求中自选或指定他人初始密码；请求中携带的密码值 SHALL NOT 被采用。初始密码 SHALL 仅在生成时一次性返回给有权限的执行者用于交付，人员资料列表与详情 SHALL NOT 返回、回显或再次读出该密码。密码交付 SHALL NOT 依赖邮箱或短信等外部通道。

#### Scenario: 建立人员时自动生成初始密码
- **WHEN** 管理员录入一名新人员
- **THEN** 系统生成初始密码并在本次响应中一次性交付，人员列表与详情中不出现该密码

#### Scenario: 录入请求不决定初始密码
- **WHEN** 建立者在录入请求中携带一个自选密码值
- **THEN** 该值不被采用，初始密码仍由系统生成

#### Scenario: 列表与详情不返回密码
- **WHEN** 读取人员列表或任一人员详情
- **THEN** 响应中不含初始密码、当前密码或密码散列

### Requirement: 密码只以带盐不可逆散列持久化
密码 SHALL 只以带盐的不可逆散列形式持久化，SHALL NOT 以明文、可逆加密或其他可还原形式保存或读取。所有写入路径（人员建立、引导创建、本人改密、管理员重置）SHALL 经同一转换入口完成散列与持久化，SHALL NOT 对同一密码叠加两道密码散列（双重散列）。除建立人员或管理员重置完成时对系统刚生成的密码所做的一次性交付外，密码原文与散列值 SHALL NOT 出现在日志、错误信息、通用查询与资料读取响应中；该一次性交付 SHALL NOT 写入日志或指标，也 SHALL NOT 在交付之后被再次读出。散列算法与工作因子的安全取值引用 `backend--security`。

#### Scenario: 持久化的是带盐散列
- **WHEN** 直接检查用户存储中的密码列
- **THEN** 只见带盐散列，无法还原出可用的密码原文

#### Scenario: 唯一例外是一次性交付
- **WHEN** 检查任一已有密码的读取、查询或错误响应
- **THEN** 均不返回密码原文；只有建立人员或管理员重置完成时，系统刚生成的密码才对本次经授权的操作者返回一次，之后不可再读出

#### Scenario: 同一密码两次入库不可比
- **WHEN** 两个账号使用相同密码
- **THEN** 存储中的散列值因各自盐不同而不同，不能据相等判断两账号同密码

#### Scenario: 不叠加第二道散列
- **WHEN** 检查任一写入路径的实现
- **THEN** 密码原文只被转换一次，不存在对已散列值再次散列

### Requirement: 用户可修改自己的密码
后端 SHALL 为经认证的用户提供修改本人密码的能力，且 SHALL 核验请求者身份与目标账号一致。改密 SHALL 以当前密码核验（或 `backend--security` 认可的等价重认证）确认操作者为本人，SHALL NOT 仅凭持有的会话凭据改密。新密码 SHALL 按本规格的不可逆散列合同持久化，SHALL NOT 以明文持久化或出现在任何读取响应中；失败 SHALL 不改变有效密码。修改成功后旧密码 SHALL 立即不再可用于登录。凭据校验与失败处理合同见 `backend--security`，页面入口见 `frontend--field-profile`。

#### Scenario: 本人改密
- **WHEN** 已认证用户核验当前密码后成功修改本人密码
- **THEN** 后续登录接受新密码，不再接受旧密码，响应不返回密码内容

#### Scenario: 更改他人密码
- **WHEN** 用户通过本人改密能力指定另一个账号
- **THEN** 拒绝该请求，不以一般资料修改权限代替密码身份校验

#### Scenario: 失败不改变有效密码
- **WHEN** 当前密码核验失败或新密码不被接受
- **THEN** 原密码仍可用于登录，存储不被部分改写

### Requirement: 管理员以独立授权重置他人密码
重置他人密码 SHALL 是独立的授权动作，只由具备管理员角色的人员执行；SHALL NOT 由资料编辑代替，资料编辑请求 SHALL NOT 接受或改写他人密码。重置后 SHALL 由系统自动生成新密码并一次性返回给有权限的执行者用于交付，旧密码 SHALL 立即不再可用于登录；非管理员 SHALL NOT 重置。重置 SHALL NOT 依赖邮箱或短信等外部通道。页面入口与呈现见 `frontend--admin-personnel`。

#### Scenario: 管理员重置
- **WHEN** 管理员对另一名人员发起密码重置
- **THEN** 系统生成新密码并在本次响应中一次性返回，旧密码不再可用于登录

#### Scenario: 资料编辑不能改密码
- **WHEN** 有资料修改权限的人员在资料修改请求中携带他人新密码
- **THEN** 该值不被接受，目标账号密码不变

#### Scenario: 非管理员重置
- **WHEN** 不具备管理员角色的用户请求重置他人密码
- **THEN** 系统按管理员限制拦截，不生成也不返回新密码

### Requirement: 退出登录使当前会话失效
后端 SHALL 支持用户退出当前登录会话。退出 SHALL 由服务端使该会话凭据不再允许访问需认证的资源，SHALL NOT 以客户端清除本地状态作为唯一效果；重复退出同一会话 SHALL 不重新启用它。凭据的存储与撤销机制 SHALL 按 `backend--security` 的会话合同实现，SHALL NOT 作为未决问题挂起。退出 SHALL NOT 删除账号或业务数据，本次只约束当前会话，不规定其他设备的会话策略。

#### Scenario: 退出后复用原凭据
- **WHEN** 用户成功退出并再次使用该会话的凭据请求业务资源
- **THEN** 拒绝认证访问，不以客户端清除页面作为唯一退出效果

#### Scenario: 重复退出
- **WHEN** 用同一凭据再次请求退出
- **THEN** 该凭据仍处于失效状态，不因再次调用而恢复

### Requirement: 首次登录与后续登录使用同一权限来源
后端 SHALL 在第一次成功登录时依据持久化用户的职位和有效权限配置提供权限事实。每次受保护操作 SHALL 执行服务端授权，SHALL NOT 将首次登录视为默认管理员或完全放行，也 SHALL NOT 依赖前端按钮状态决定权限。

#### Scenario: 员工首次登录
- **WHEN** 一名员工首次登录并尝试修改目标内容
- **THEN** 按员工对应目标增改的拦截配置拒绝，不因第一次登录放行

#### Scenario: 伪造客户端职位
- **WHEN** 员工在请求中声称自己是管理员
- **THEN** 仍使用经过认证并由用户模块确认的职位，不采用客户端声明

### Requirement: 在岗人员计数排除已离职用户
用户模块 SHALL 为管理端首页提供当前可查看范围内的在岗人员记录数，计数 SHALL 排除标记为 `DISABLED` 的用户。计数读取 SHALL 遵循用户资源查看权限，SHALL NOT 返回密码、个人明细或推测数值；无记录 SHALL 返回零，查询失败 SHALL 返回可识别的失败而不是零。

#### Scenario: 离职后不计入在岗人数
- **WHEN** 有查看权限的操作者读取在岗人数，且一名人员已标记 `DISABLED`
- **THEN** 该人员不计入结果，其他有效用户各计一次

#### Scenario: 空集合与查询失败不同
- **WHEN** 分别读取空人员集合与遇到持久化查询失败
- **THEN** 前者返回零，后者返回统一失败响应，不能把失败显示为真实零人

### Requirement: 用户业务失败映射到稳定错误码
用户模块 SHALL 使用 `backend--server-foundation` 的响应结构和稳定 code，失败不改变既有资料或有效密码；认证失败及限流另遵循 `backend--security`。人员查询与计数失败 SHALL NOT 返回伪造资料或零值。

#### Scenario: 用户失败按操作条件映射
- **WHEN** 用户操作出现下表所列失败
- **THEN** 返回对应稳定 code 和 HTTP 状态，并保持所列数据效果

| code | HTTP | 触发条件与效果 |
|---|---|---|
| `VALIDATION_FAILED` | 400 | 已确定字段或职位取值非法，指明字段且不保存 |
| `NOT_FOUND` | 404 | 目标用户不存在，不建立孤立关系或重置结果 |
| `FORBIDDEN` | 403 | 非管理员增删人员或重置他人密码、越权修改资料或通过本人改密指定他人；目标不变 |
| `UNAUTHENTICATED` | 401 | 当前密码核验失败或会话无效；不返回密码内容 |
| `STATE_CONFLICT` | 409 | 已明确唯一键的写入冲突；不自行为未决基础信息新增唯一约束 |
| `INTERNAL_ERROR` | 500 | 持久化或事务失败，保留原有效密码与资料，不交付未提交的新密码 |

#### Scenario: 重置失败不交付新密码
- **WHEN** 管理员重置的事务未提交成功
- **THEN** 返回统一失败，原密码仍有效，不交付尚未生效的新密码

#### Scenario: 无权限与不存在分别处理
- **WHEN** 非管理员请求重置已知用户密码，或管理员指定不存在的用户
- **THEN** 分别返回 `FORBIDDEN` 与 `NOT_FOUND`，文案不返回目标资料或内部查询细节

## 边界与依赖

本规格统一使用「密码」一词。登录标识与令牌的具体形式由实现选择，受 `backend--security` 合同约束并在接口契约中固定。用户基础信息以姓名、年龄、职位名、电话号码和 MBTI 为闭集，本轮不追加身份证、地址、邮箱、工号等字段，也不从组织关系反推新的用户列。管理端职位准入校验与职位权限引用 `backend--role-permission`，凭据失败与准入拒绝的区分引用 `backend--security`；密码安全转换与持久化引用 `backend--data-access`；实体逻辑删除与多公司预留引用 `backend--data-model-common`。

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 用户 | Epic | [71163316 用户业务表模块](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163316) | 用户记录职位联系信息与个人信息、职位集合与分层、人员增删仅限管理员、完整的人员生命周期、用户读写采用用户资源权限、电话号码属于用户基础信息、账号由具备管理权限的人员建立并自动生成初始密码、密码只以带盐不可逆散列持久化、用户可修改自己的密码、管理员以独立授权重置他人密码、退出登录使当前会话失效、首次登录与后续登录使用同一权限来源（用户 段） |
| 用户 | Feature | [71163319 人员身份与个人信息](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163319) | 用户记录职位联系信息与个人信息、职位集合与分层、人员增删仅限管理员、完整的人员生命周期、用户读写采用用户资源权限、电话号码属于用户基础信息、账号由具备管理权限的人员建立并自动生成初始密码、管理员以独立授权重置他人密码 |
| 用户 | Story | [71163322 管理员录入与变更人员](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163322) | 用户记录职位联系信息与个人信息、人员增删仅限管理员、完整的人员生命周期、账号由具备管理权限的人员建立并自动生成初始密码 |
| 用户 | Story | [71163328 查看人员资料](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163328) | 用户记录职位联系信息与个人信息、用户读写采用用户资源权限 |
| 用户 | Story | [71163331 电话号码按文本保存读取](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163331) | 电话号码属于用户基础信息 |
| 用户 | Story | [71163334 职位取值与层级事实](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163334) | 职位集合与分层 |
| 用户 | Story | [71163957 管理员独立授权重置他人密码](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163957) | 管理员以独立授权重置他人密码 |
| 用户 | Feature | [71163337 个人资料与本人操作](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163337) | 用户读写采用用户资源权限、密码只以带盐不可逆散列持久化、用户可修改自己的密码 |
| 用户 | Story | [71163339 陈列并修改个人信息](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163339) | 用户读写采用用户资源权限 |
| 用户 | Story | [71163345 本人修改密码](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163345) | 密码只以带盐不可逆散列持久化、用户可修改自己的密码 |
| 用户 | Feature | [71163349 登录会话与退出](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163349) | 退出登录使当前会话失效、首次登录与后续登录使用同一权限来源 |
| 用户 | Story | [71163352 退出登录与会话失效](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163352) | 退出登录使当前会话失效 |
| 用户 | Story | [71163354 首次登录与后续登录使用同一权限来源](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163354) | 首次登录与后续登录使用同一权限来源 |
| 公共能力 | Epic | [71163317 公共能力模块（非业务表）](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317) | 在岗人员计数排除已离职用户、用户业务失败映射到稳定错误码（公共能力 段） |
| 公共能力 | Feature | [71163320 服务端基础与公共数据约束](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163320) | 用户业务失败映射到稳定错误码 |
| 公共能力 | Story | [71163326 统一响应体与集中异常处理](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163326) | 用户业务失败映射到稳定错误码 |
| 公共能力 | Feature | [71163944 管理端首页跨模块指标](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163944) | 在岗人员计数排除已离职用户 |
| 公共能力 | Story | [71163947 管理端首页五项指标取自各表真实计数](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163947) | 在岗人员计数排除已离职用户 |
