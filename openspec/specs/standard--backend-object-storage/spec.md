# standard--backend-object-storage Specification

## Purpose

定义后端公共 OSS 对象存取的职责、部署配置、凭证来源、错误分类和资源边界。各业务资源自行维护对象引用、文件校验及授权，共享能力不建立文件业务实体，也不以本地文件系统作为替代存储。

## Requirements

### Requirement: 对象存取与业务文件准入分责

公共存储 SHALL 提供按对象 Key 写入、读取与删除的能力，写入接受内容、长度及 Content-Type，读取返回内容与元数据。真实类型识别、业务格式白名单、大小及内容约束、身份、资源权限与归属 SHALL 由对应业务 Service 入口完成，可以调用领域校验辅助类。公共存储 SHALL NOT 持有头像等业务白名单、接收客户端路径或新增通用 HTTP 上传下载入口。各业务自行维护 Key，SHALL NOT 新增 File 表或文件仓储。

#### Scenario: Service 校验失败不触发存储
- **WHEN** 业务入口收到伪造 MIME、非法格式、超业务大小或无操作资格的上传
- **THEN** 对应 Service 拒绝请求且不调用对象写入，不修改业务引用

#### Scenario: 不同业务使用同一存储能力
- **WHEN** 测试调用方将各自已校验的 PNG 和非图片内容交给公共存储
- **THEN** 两者按各自 Key 与明确的 Content-Type 存取，公共层不套用头像格式规则，不新增第二项文件业务

### Requirement: 存储位置和凭证由环境提供

Bucket、Region、环境 Key 前缀 SHALL 为必填配置；Endpoint 可显式配置或由官方客户端依 Region 与内网选项解析，SHALL NOT 在业务源码中写实际域名、账号或角色名。ECS SHALL 通过角色凭证提供器取得并刷新临时凭证；非 ECS 开发可显式配置临时 STS 凭证。生产配置缺失、非法或凭证不可用 SHALL 明确失败，SHALL NOT 切换身份、使用匿名或长期密钥、选择其他 Bucket 或回退本地磁盘。凭证与签名 SHALL NOT 写入日志。

#### Scenario: 外部配置决定目标
- **WHEN** 两组配置分别指定不同 Bucket、Region、前缀及合法 Endpoint
- **THEN** 请求由各自配置决定，缺少必填项或 Endpoint 带账号信息、非 HTTPS 协议时初始化失败，不使用源码中的部署值

#### Scenario: 临时凭证刷新及失败
- **WHEN** 临时凭证到刷新时间，或元数据服务和凭证来源不可用
- **THEN** 客户端使用新凭证继续请求；刷新失败明确返回存储故障，不降级其他身份、不落盘且日志不包含凭证或签名

### Requirement: 对象命名空间按环境隔离

公共存储 SHALL 限定在已配置 Bucket 与环境前缀内操作。业务 SHALL 生成包含资源用途和随机标识的不可变 Key；数据库 SHALL 保存 Key 而非 Endpoint、磁盘路径或带签名 URL。Key SHALL 按 UTF-8 字节校验 OSS 长度限制，并拒绝空值、绝对位置、控制字符、越界段及前缀外操作。写入 SHALL 使用新 Key 并拒绝覆盖既有对象，重试 SHALL NOT 删除不属于本次写入的对象。。

#### Scenario: 跨环境及非法 Key 被拒
- **WHEN** 调用方尝试读取或删除其他环境前缀、空 Key、绝对 URL 或含越界段的 Key
- **THEN** 请求在发往 OSS 前失败，不访问或删除对应对象

#### Scenario: Key 冲突不覆盖不误删
- **WHEN** 新对象 Key 已存在且不属于本次上传
- **THEN** 写入明确冲突，原内容保持不变，失败补偿不删除该对象

### Requirement: 存储错误保留可判别语义

对象读取 SHALL 仅将明确的 NoSuchKey 视为对象不存在。凭证故障、AccessDenied、网络错误、限流及服务故障 SHALL 为可区分的存储异常，由业务入口映射到既有内部错误族，不伪装为无头像或权限矩阵拒绝。删除不存在对象 SHALL 幂等成功。请求超时 SHALL 视为结果不明，SHALL NOT 假定写入未发生。异常可以包含操作及请求编号，SHALL NOT 对客户端泄露 Bucket、凭证或签名。

#### Scenario: 缺失与故障分离
- **WHEN** 分别收到 NoSuchKey、AccessDenied、超时及 OSS 服务错误
- **THEN** 只有 NoSuchKey 返回对象缺失，其余保留不同存储原因且不返回伪造空内容

#### Scenario: 幂等删除与上传结果不明
- **WHEN** 重复删除一个已不存在对象，或上传已到达 OSS 但成功响应丢失
- **THEN** 前者成功；后者报告结果不明并保留本次 Key 供业务补偿，业务不得提交未经确认的新引用

### Requirement: 客户端与请求资源有明确生命周期

公共客户端 SHALL 复用连接池并在应用停止时关闭。读取流 SHALL 由调用方明确关闭；上传重试须能重新读取相同内容。连接、单次请求、总尝试时长与重试次数 SHALL 有可配置有限预算，SHALL NOT 叠加无限重试、每次创建客户端或把全部对象长期驻留内存。测试替身只用于测试装配，SHALL NOT 成为运行时本地存储选项。

#### Scenario: 连续请求释放流并复用连接
- **WHEN** 连续读取成功、读取中途异常及上传失败
- **THEN** 所有已打开响应流被关闭，客户端可继续使用，应用停止释放客户端资源

#### Scenario: 存储不可用时有界失败
- **WHEN** OSS 持续不可达或返回可重试错误
- **THEN** 调用在配置总预算内终止，不叠加无限重试、不改变业务引用、不写本地文件

### Requirement: 清理枚举仅返回受限对象元信息

公共存储 MAY 为补偿清理提供前缀分页枚举，只返回 Key、修改时间和继续游标等必要元信息。调用 SHALL 限于当前环境及指定资源前缀，每批数量与单轮页数须受配置约束，不一次载入整个 Bucket。业务是否仍引用对象 SHALL 由该业务判断；公共存储 SHALL NOT 查询用户表或自行决定对象可删除。

#### Scenario: 分页清理不扫描其他用途
- **WHEN** 清理头像前缀且 Bucket 还含其他环境或用途的对象
- **THEN** 枚举只返回目标前缀的有限批次与继续游标，不返回其他对象或批量读取对象正文

#### Scenario: 枚举失败不执行猜测删除
- **WHEN** 枚举中途网络失败或分页预算耗尽
- **THEN** 本轮停止或保存继续位置，后续可重新枚举，不以缺失页推导对象或业务引用不存在

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 公共能力 | Story | [71310005 对象存储访问、配置与隔离](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71310005) | 对象存取与业务文件准入分责、存储位置和凭证由环境提供、对象命名空间按环境隔离、存储错误保留可判别语义 |
| 公共能力 | Story | [71310006 对象存储资源生命周期与清理枚举](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71310006) | 客户端与请求资源有明确生命周期、清理枚举仅返回受限对象元信息 |
