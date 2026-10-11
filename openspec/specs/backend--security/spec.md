# backend--security Specification

## Purpose

登录凭据的安全合同：失败结果的对外统一、撞库与暴力尝试的频控与失败防护、可观测参数、拒绝与恢复行为、日志与响应的不泄露、密码散列与校验的性质，以及会话凭据的服务端失效。本合同供用户、管理端登录与各页面引用；SHALL NOT 修改职位、资源权限矩阵或管理端准入等业务角色规则。技术阈值与实现机制取安全默认值并保留部署可配置，不作为未决业务问题挂起。

## Requirements

### Requirement: 登录失败对外只呈现统一结果
对登录请求，用户名不存在、密码错误与账号已停用 SHALL 产生同一对外结果：相同的结构化错误 code、相同的 HTTP 状态与相同的安全 message，且响应字段与可观测耗时 SHALL NOT 给出可用于区分账号是否存在或是否停用的差异。

#### Scenario: 三种输入结果一致
- **WHEN** 分别以不存在的用户名、错误密码、已停用账号的正确密码发起登录
- **THEN** 三次响应在 code、HTTP 状态与 message 上一致，调用方无法据响应分辨是哪一种

#### Scenario: 不转述可区分的服务端原话
- **WHEN** 登录失败结果返回给客户端
- **THEN** 客户端获得统一安全文案，不包含「用户名不存在」或「密码错误」这类可区分原话

### Requirement: 失败尝试的次数与频率防护
系统 SHALL 对登录失败实施频控与失败次数防护，使同一账号的连续尝试与同一来源向多个账号的分发尝试都受到限制：达到阈值后 SHALL 拒绝或延迟后续尝试，防护期内即使提交正确凭据 SHALL NOT 直接放行。阈值、窗口与延迟 SHALL 取安全默认值并可由部署配置调整，SHALL NOT 由调用方或客户端指定。

#### Scenario: 连续失败触发防护
- **WHEN** 对同一账号连续提交超过阈值的失败登录
- **THEN** 后续尝试在窗口内被拒绝或延迟，不返回登录成功

#### Scenario: 分发尝试被限制
- **WHEN** 同一来源在一段时间内向大量不同账号提交尝试
- **THEN** 防护按来源维度限制该批尝试，不只按单账号计数

#### Scenario: 阈值可部署调整
- **WHEN** 部署方调整频控相关配置并重启
- **THEN** 新阈值生效，无需改动业务代码或角色矩阵

### Requirement: 防护有明确的拒绝、恢复与过期行为
防护触发后的拒绝 SHALL 有明确的有效期，并在尝试停止或有效期届满后自动恢复，SHALL NOT 永久锁死账号或要求改库、删数据才能恢复；重复触发可延长拒绝，但 SHALL 有上限。防护期内的尝试 SHALL NOT 改变账号状态或密码。

#### Scenario: 到期自动恢复
- **WHEN** 防护有效期届满且期间无新的失败
- **THEN** 合法凭据可再次登录，无需人工改动数据

#### Scenario: 恢复不以明文为代价
- **WHEN** 检查防护与恢复流程
- **THEN** 不存在为恢复而记录或输出明文密码的步骤

### Requirement: 认证事件与防护可观测
系统 SHALL 记录可观测的认证与防护计数（至少：尝试、失败、触发防护、被拒绝），并可按时间与来源过滤，用于发现正在进行的攻击与防护失效；指标与日志 SHALL NOT 出现明文密码、散列值、令牌或可直接复用的凭据，建立或重置时的一次性交付值 SHALL NOT 写入日志或指标。

#### Scenario: 攻击量可观测
- **WHEN** 发生一波高频失败尝试
- **THEN** 可从计数看出失败量与触发防护的次数，并可按来源与时间过滤

#### Scenario: 指标不含凭据
- **WHEN** 检查日志与指标内容
- **THEN** 不包含明文密码、密码散列或会话令牌

### Requirement: 凭据只经不可逆散列校验
密码校验 SHALL 以存储的带盐散列进行不可逆比对，SHALL NOT 支持明文比较或可逆解密。散列 SHALL 由带盐、工作因子可调的自适应算法产生（如 Argon2id、scrypt；遗留实现可用 bcrypt 且工作因子不低于 10），算法与参数 SHALL 随散列存储以支持将来升级；SHALL NOT 对同一密码叠加两道密码散列（双重散列）。除建立账号或经独立授权的管理员重置在完成时对系统刚生成的密码所做的一次性交付外，密码原文与散列值 SHALL NOT 出现在日志、错误信息、通用查询与登录响应或 URL 中；该一次性交付 SHALL NOT 写入日志或指标，也 SHALL NOT 在交付之后被再次读出。

#### Scenario: 校验针对散列
- **WHEN** 提交正确密码
- **THEN** 系统以存储散列完成比对并放行，过程中不解密还原密码

#### Scenario: 唯一例外是一次性交付
- **WHEN** 检查任一已有密码的读取、查询、登录失败与错误响应
- **THEN** 均不返回密码原文；只有建立账号或经独立授权的管理员重置完成时，系统刚生成的密码才对本次经授权的操作者返回一次，之后不可再读出

#### Scenario: 参数可升级
- **WHEN** 提高工作因子后用户下一次成功登录
- **THEN** 可用新参数重新散列，除登录时提供的密码外不需要额外明文

#### Scenario: 不双重散列
- **WHEN** 检查任一密码写入路径
- **THEN** 密码原文只被转换一次，不存在对已散列值再次散列

### Requirement: 会话凭据退出后服务端失效
系统 SHALL 使退出操作在服务端撤销当前会话凭据：退出成功后该凭据 SHALL 不再可用于访问需认证的资源，SHALL NOT 以客户端清除本地状态作为唯一效果；撤销 SHALL NOT 被重复退出或重放恢复。凭据 SHALL 有有效期（至少包含绝对到期），过期凭据 SHALL 被拒绝。

#### Scenario: 撤销后复用被拒
- **WHEN** 退出后用原凭据请求需认证资源
- **THEN** 服务端拒绝，客户端是否清除本地状态不影响该结论

#### Scenario: 重复退出不恢复
- **WHEN** 对同一凭据重复调用退出
- **THEN** 凭据仍失效，不因再次调用而恢复

#### Scenario: 过期凭据被拒
- **WHEN** 使用已过期的凭据请求资源
- **THEN** 按未认证处理，不因曾在有效期内使用过而放行

### Requirement: 不泄露账号存在性的辅助行为
除登录本身外，SHALL NOT 提供可用于枚举账号存在性的入口或响应差异（如未认证即可查询账号状态、按用户名返回不同错误）。管理端登录的职位准入校验 SHALL 只对已通过凭据校验的请求执行，并按其自身规格返回准入结果；本条 SHALL NOT 改变该准入结果，也 SHALL NOT 把准入拒绝改写成凭据失败。

#### Scenario: 无枚举入口
- **WHEN** 未认证状态下探测系统入口
- **THEN** 不存在按用户名返回账号是否存在或是否停用的公开响应

#### Scenario: 准入只在校验之后
- **WHEN** 凭据校验未通过的请求命中管理端登录
- **THEN** 返回统一凭据失败结果，不提前进入职位准入判定

### Requirement: 凭据形式由实现选择但受本合同约束
登录标识（用户名或等价标识）与令牌的具体形式、存储与传输机制 SHALL 由实现选择并在接口契约中固定；无论选择如何，本规格的统一失败结果、不可逆散列、频控防护、不泄露与退出撤销合同 SHALL 成立。该实现选择 SHALL NOT 作为未决业务问题挂起，也 SHALL NOT 引入邮箱、短信或第三方身份平台。

#### Scenario: 更换令牌机制不改变合同
- **WHEN** 实现把令牌从不透明字符串改为其他形式
- **THEN** 统一失败、不泄露与退出撤销仍被验证通过

#### Scenario: 不引入外部通道
- **WHEN** 检查凭据交付与恢复涉及的系统
- **THEN** 不存在邮箱、短信或第三方身份平台的依赖

### Requirement: 不改变业务角色矩阵
本规格的凭据与防护合同 SHALL NOT 修改 `backend--role-permission` 的职位集合、资源权限矩阵、管理端准入名单或各资源的业务前提；频控与防护 SHALL 对所有职位一致适用，SHALL NOT 以职位作为放行或拒绝安全防护的条件。

#### Scenario: 矩阵不变
- **WHEN** 对照权限矩阵与准入名单检查本规格
- **THEN** 两者保持原值，防护只作用于认证尝试本身

#### Scenario: 防护不分职位
- **WHEN** 管理员与员工同样触发失败阈值
- **THEN** 两者都被防护，不因职位较高而免于频控

## 边界与依赖

本规格以可验收的安全行为表述凭据与防护合同，不硬编码未授权的业务数字。密码的持久化落点与读取形状引用 `backend--data-access`；用户表的业务字段、人员建立与管理端重置流程引用 `backend--user`；错误响应结构与错误族映射引用 `backend--server-foundation`；传输层加密引用 `backend--transport-security`；阈值等运行参数引用 `backend--server-foundation` 的分环境配置。第三方身份平台、邮箱、短信、CAPTCHA 与多因素认证不在本轮范围内，未获授权不引入。

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 用户 | Epic | [71163316 用户业务表模块](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163316) | 凭据只经不可逆散列校验、会话凭据退出后服务端失效、凭据形式由实现选择但受本合同约束（用户 段） |
| 用户 | Feature | [71163337 个人资料与本人操作](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163337) | 凭据只经不可逆散列校验、凭据形式由实现选择但受本合同约束 |
| 用户 | Story | [71163345 本人修改密码](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163345) | 凭据只经不可逆散列校验、凭据形式由实现选择但受本合同约束 |
| 用户 | Feature | [71163349 登录会话与退出](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163349) | 会话凭据退出后服务端失效 |
| 用户 | Story | [71163352 退出登录与会话失效](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163352) | 会话凭据退出后服务端失效 |
| 公共能力 | Epic | [71163317 公共能力模块（非业务表）](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317) | 登录失败对外只呈现统一结果、失败尝试的次数与频率防护、防护有明确的拒绝、恢复与过期行为、认证事件与防护可观测、不泄露账号存在性的辅助行为、不改变业务角色矩阵（公共能力 段） |
| 公共能力 | Feature | [71163338 系统范围与能力边界](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163338) | 不改变业务角色矩阵 |
| 公共能力 | Story | [71163353 权限按职位角色判定](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163353) | 不改变业务角色矩阵 |
| 公共能力 | Feature | [71163945 认证安全与失败防护](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163945) | 登录失败对外只呈现统一结果、失败尝试的次数与频率防护、防护有明确的拒绝、恢复与过期行为、认证事件与防护可观测、不泄露账号存在性的辅助行为 |
| 公共能力 | Story | [71163951 登录失败统一呈现与频率防护](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163951) | 登录失败对外只呈现统一结果、失败尝试的次数与频率防护、防护有明确的拒绝、恢复与过期行为、认证事件与防护可观测、不泄露账号存在性的辅助行为 |
