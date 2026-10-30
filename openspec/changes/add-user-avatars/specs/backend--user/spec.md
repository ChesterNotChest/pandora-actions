# Spec Delta

## ADDED Requirements

### Requirement: 用户头像路径由服务端生成并持久化

`app_user` SHALL 增加可空头像列 `avatar_path`，只保存服务端生成的 storage 相对路径，形如 `avatars/{userId}/{uuid}.png`。客户端上传请求 SHALL NOT 接收、改写或回传路径、文件名、扩展名或任意存储位置；服务端 SHALL 从当前登录用户与随机标识生成路径。

头像未设置时列 SHALL 为 `null`，SHALL NOT 以空串或外部 URL 哨兵占位。用户详情与摘要 SHALL 只暴露服务端生成的 `avatarUrl`（相对本服务、带版本参数，未设置时为 `null`），SHALL NOT 暴露磁盘绝对路径、`avatar_path` 原文或可被客户端拼接读取的任意文件路径。

#### Scenario: 本人首次上传生成受控路径
- **WHEN** 本人上传一张合法 PNG 或 JPEG
- **THEN** 数据库保存 `avatars/{本人 userId}/{服务端生成标识}.png`
- **AND** 响应中的 `avatarUrl` 指向本服务的头像读取入口，不包含存储 root 或客户端提供的文件名

#### Scenario: 客户端不能提交路径
- **WHEN** 上传请求在 multipart 中夹带 `path`、`filename` 规范外的目标路径或任意文件系统位置
- **THEN** 服务端只使用文件字节并自行生成路径，请求中的路径值不落库、不参与读取

#### Scenario: 未设置头像
- **WHEN** 用户从未上传头像
- **THEN** `avatar_path` 为 `null`，详情与摘要的 `avatarUrl` 为 `null`
- **AND** 读取接口返回不存在，而不是空文件或外部素材

### Requirement: 本人头像上传与图片校验

系统 SHALL 提供仅作用于当前登录用户的头像上传入口，不接收目标用户标识；SHALL NOT 新增管理员代他人上传头像的入口，也 SHALL NOT 因管理员或创始人同层级而扩大管辖。上传 SHALL 无审核、无待审状态，成功即生效。

服务端 SHALL 忽略客户端声明的 MIME 与文件名，按真实图片内容校验：文件体积 SHALL 不超过 2 MiB；真实格式 SHALL 为 PNG 或 JPEG；可解码尺寸 SHALL 不小于 16×16，原始尺寸 SHALL 不超过 4096×4096 且不超过 1600 万像素。通过校验后 SHALL 等比缩放到最长边不超过 512 像素并统一重编码为 PNG，再写入存储；SHALL NOT 原样保存客户端文件。

任何体积、格式、尺寸或解码失败 SHALL 返回 `VALIDATION_FAILED` 并定位 `file`，SHALL NOT 写入新文件或改变旧头像。

#### Scenario: PNG/JPEG 合法上传
- **WHEN** 本人上传不超过 2 MiB、尺寸合法的 PNG 或 JPEG
- **THEN** 服务端解码、缩放并以 PNG 落盘，数据库头像路径更新，响应返回新的 `avatarUrl`

#### Scenario: 超过 2 MiB
- **WHEN** 上传文件超过 2 MiB
- **THEN** 返回 `VALIDATION_FAILED(file)`，旧头像路径与旧文件均不变

#### Scenario: 伪 MIME、GIF 与不可解码文件
- **WHEN** 上传扩展名为 `.png` 但真实内容为文本、GIF、WebP 或无法解码的字节
- **THEN** 服务端按真实格式拒绝并返回 `VALIDATION_FAILED(file)`，不保存为图片

#### Scenario: 尺寸过小或过大
- **WHEN** 上传可识别但小于 16×16、或宽高超过 4096、或总像素超过 1600 万的图片
- **THEN** 返回 `VALIDATION_FAILED(file)`，不进行全量解码落盘，旧头像保持不变

#### Scenario: 上传不存在审核态
- **WHEN** 本人上传成功
- **THEN** 头像立即成为当前头像，接口与数据中不存在审核、待审或驳回状态

### Requirement: 头像读取服从用户可见权限

头像读取 SHALL 要求认证凭据，并 SHALL 使用与用户详情相同的 `user:view` 权限判定决定是否可读。无有效凭据 SHALL 返回未认证；无查看权限 SHALL 返回 `FORBIDDEN`；头像未设置、文件缺失或路径越界 SHALL 返回 `NOT_FOUND`。读取 SHALL NOT 扩大可见范围，也 SHALL NOT 允许未认证的静态路径或公开目录直接访问。

#### Scenario: 有查看权限的同事读取
- **WHEN** 已认证用户按现有 `user:view` 权限可查看目标用户详情，且目标已设置头像
- **THEN** 同一认证请求可读取该头像字节，响应为图片内容类型

#### Scenario: 无权限读取
- **WHEN** 当前身份按用户详情权限不可查看目标用户
- **THEN** 头像读取返回 `FORBIDDEN`，不返回图片字节

#### Scenario: 未认证读取
- **WHEN** 请求未携带有效认证凭据
- **THEN** 返回未认证，不返回头像文件

#### Scenario: 未设置或文件缺失
- **WHEN** 目标用户 `avatar_path` 为 `null`，或对应文件已不存在
- **THEN** 返回 `NOT_FOUND`，前端回退文字头像

### Requirement: 头像替换失败保留旧值并补偿文件

头像替换 SHALL 先写新文件、再在数据库事务中更新用户行；数据库提交成功后才允许删除旧文件。新文件写入失败、数据库更新失败或事务回滚 SHALL 保留旧 `avatar_path` 与旧文件，并删除本次新文件；旧文件删除失败 SHALL 只记录诊断日志，SHALL NOT 回滚已提交的新头像。

并发替换同一用户头像 SHALL 串行化，SHALL NOT 留下两个被数据库引用的新文件；未被引用的新文件 SHALL 被补偿删除。

#### Scenario: 数据库更新失败
- **WHEN** 新文件写入成功但数据库更新抛出异常
- **THEN** 事务回滚，旧头像路径仍在，本次新文件被删除，读取仍返回旧头像

#### Scenario: 新文件写入失败
- **WHEN** 存储不可写或原子移动失败
- **THEN** 旧头像路径与旧文件保持不变，接口返回可识别失败，不执行数据库更新

#### Scenario: 提交后清理旧文件
- **WHEN** 新头像事务提交成功
- **THEN** 数据库指向新文件，旧文件被尽力删除；旧文件删除失败不影响新头像可读

#### Scenario: 路径穿越
- **WHEN** 数据库中出现 `../`、绝对路径或解析后位于配置 root 之外的头像路径
- **THEN** 读取按不存在处理并返回 `NOT_FOUND`，不读取 root 之外的文件
