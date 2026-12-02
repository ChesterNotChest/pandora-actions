# backend--user Spec Delta

## MODIFIED Requirements

### Requirement: 用户头像路径由服务端生成并持久化

`app_user` SHALL 使用可空 `avatar_object_key` 保存服务端生成的 OSS Key，形如 `{环境前缀}/avatars/{userId}/{uuid}.png`。未设置为 null。旧 `avatar_path` SHALL 删除，其测试数据直接弃置，不复制、不重命名为新字段、不双读或双写。客户端 SHALL NOT 指定对象位置。用户详情与摘要仍只返回相对本服务、带随机版本参数的 `avatarUrl`，不暴露对象 Key、OSS 地址或签名 URL，不增加 File 表及文件外键。

#### Scenario: 本人首次上传生成受控路径
- **WHEN** 本人上传合法图片并完成提交
- **THEN** 新列保存当前环境内本人名下的新对象 Key，响应仍为 `/api/users/{userId}/avatar?v={uuid}`

#### Scenario: 客户端不能提交路径
- **WHEN** 上传含外部 URL、文件名、其他用户或环境的对象位置
- **THEN** 服务端不采用这些值，只根据本人身份和随机标识生成对象 Key，不读取或覆盖客户端指定对象

#### Scenario: 未设置头像
- **WHEN** 用户从未上传，或升级后仅有被弃置的旧测试头像
- **THEN** `avatar_object_key` 与 `avatarUrl` 均为 null，读取返回 NOT_FOUND，不寻找旧目录或旧字段

### Requirement: 本人头像上传与图片校验

本人头像上传 SHALL 仅作用于当前登录用户，不新增代他人上传入口，无审核态。头像 Service SHALL 校验真实内容而非相信 MIME 或文件名：不超过 2 MiB，格式 PNG/JPEG，宽高 16–4096 且不超过 1600 万像素；等比缩放到最长边不超过 512 后统一重编码为 PNG。通过后才以 `image/png` 写 OSS。校验可委托头像辅助类，但 SHALL NOT 移入控制器或公共 OSS 层。HTTP 传输大小上限继续保留。

#### Scenario: PNG/JPEG 合法上传
- **WHEN** 本人上传合法 PNG 或 JPEG，包括声明 MIME 不准确但真实内容合法的图片
- **THEN** Service 校验、缩放与重编码，OSS 仅收到处理后的 PNG 和 `image/png`，提交后立即生效

#### Scenario: 超过 2 MiB
- **WHEN** 上传超过 2 MiB 的内容
- **THEN** 返回 `VALIDATION_FAILED(file)`，不调用 OSS，不改变旧对象或引用

#### Scenario: 伪 MIME、GIF 与不可解码文件
- **WHEN** 声明 PNG 的内容实际为文本、GIF、WebP 或不可解码数据
- **THEN** Service 拒绝为 `VALIDATION_FAILED(file)`，公共存储不被调用

#### Scenario: 尺寸过小或过大
- **WHEN** 宽高小于 16、大于 4096 或总像素超过 1600 万
- **THEN** 按 file 字段拒绝，在完整解码及写 OSS 前结束，旧头像保持

#### Scenario: 上传不存在审核态
- **WHEN** 合法上传成功
- **THEN** 头像立即生效，接口与数据库不增加审核、待审或驳回状态

### Requirement: 头像读取服从用户可见权限

头像读取 SHALL 保留有效认证和与用户详情同源的 `user:view` 判定，在通过后才读取本人所请求目标的合法对象 Key。未认证及业务无权分别返回既有错误；引用为空、Key 非法、用户归属不符或 OSS 明确 NoSuchKey 返回 NOT_FOUND。OSS 凭证、拒绝、网络和服务故障 SHALL 返回内部错误而非伪造 NOT_FOUND。仍经后端返回 PNG、版本 ETag 与既有私有缓存语义，不开放 Bucket 或直链读取旁路。

#### Scenario: 有查看权限的同事读取
- **WHEN** 已认证人员有目标查看权且目标引用的对象存在
- **THEN** 返回 PNG 字节、既有版本 ETag 及私有缓存头，不返回 OSS 地址或 Key

#### Scenario: 无权限读取
- **WHEN** 当前人员没有目标 `user:view` 权限
- **THEN** 返回 FORBIDDEN，OSS 读取不被调用

#### Scenario: 未认证读取
- **WHEN** 请求无有效认证
- **THEN** 返回未认证，OSS 读取不被调用

#### Scenario: 未设置或文件缺失
- **WHEN** 目标引用为空或 OSS 明确返回 NoSuchKey
- **THEN** 返回 NOT_FOUND，前端沿用文字头像，不查询本地存储

#### Scenario: 非法对象引用与存储故障
- **WHEN** 引用属于其他用户、其他环境、绝对 URL 或越界段，或合法引用读取时 OSS 拒绝、超时或故障
- **THEN** 非法引用在访问 OSS 前按 NOT_FOUND 拒绝；合法引用的存储故障按内部错误返回，不改变数据库引用

### Requirement: 头像替换失败保留旧值并补偿文件

头像替换 SHALL 在真实数据库事务持有用户生命周期行锁后，生成唯一新 Key、写入并确认新对象，再更新引用。明确回滚才补偿删除本次新对象；提交成功才删除旧对象。提交结果不明 SHALL 不猜测删除，须在新事务取同一用户锁核实当前引用。清理失败 SHALL 不覆盖原错误或将已提交更新报成失败；未引用对象进入后续清理。并发替换及清理共用用户锁，SHALL NOT 删除当前引用或 Key 冲突的原对象。

#### Scenario: 数据库更新失败
- **WHEN** 新对象写入成功，但更新、flush 或实际提交失败并明确回滚
- **THEN** 旧引用和旧对象保持，新对象执行补偿删除；删除失败不掩盖数据库错误，后续清理可回收

#### Scenario: 新文件写入失败
- **WHEN** OSS 明确拒绝上传，或实际已写入但响应超时
- **THEN** 不提交新引用，旧头像保持；结果不明的新 Key 在确认未被引用后清理，Key 冲突时不删除原对象

#### Scenario: 提交后清理旧文件
- **WHEN** 数据库提交成功且旧对象删除成功或失败
- **THEN** 新引用与新对象有效，上传返回成功；失败的旧对象后续重试回收，不回滚或清除新头像

#### Scenario: 路径穿越
- **WHEN** 数据库引用含越界段、绝对位置或其他用户的 Key
- **THEN** 读取返回 NOT_FOUND，补偿和后台清理均不借该引用删除外部对象

#### Scenario: 并发替换与结果不明
- **WHEN** 两次替换并发，或一次提交状态暂时不明
- **THEN** 按同一用户行锁串行；不明时保留对象，后续持锁按最新已提交引用判定，不删除任何当前有效头像

## ADDED Requirements

### Requirement: 头像无引用对象可在退出后恢复清理

头像业务 SHALL 分页清理当前环境头像命名空间内超过宽限期的无引用对象。删除前 SHALL 校验 Key 形状、用户归属，并在独立事务持有同一用户行锁读取最新引用；有引用、锁超时、查询失败、状态不明或无法解析均跳过。不得只依赖内存队列、日志或事务回调。扫描频率、批次、页数和宽限期须可配置；仅清理头像，不清空 Bucket 或其他用途。失败记录对象标识和原因并由后续扫描重试，不记录凭证。

#### Scenario: 崩溃与补偿失败后回收
- **WHEN** 进程在 PUT 后提交前退出、提交后删旧对象前退出，或补偿删除失败，随后应用恢复并执行清理
- **THEN** 宽限期后无引用的新旧对象被回收，当前引用对象保留，清理失败可在后续扫描重试

#### Scenario: 清理不干扰在途替换
- **WHEN** 清理与同一用户上传并发，或对象尚在宽限期
- **THEN** 在途操作由用户锁保护；新近对象跳过，当前引用不被删除，锁或数据库失败不被解释为无引用

#### Scenario: 未知命名与其他业务对象保留
- **WHEN** 扫描遇到不合法头像 Key、无法确定用户归属、其他用途或其他环境的对象
- **THEN** 不删除这些对象，仅记录需要定位的受管前缀内异常，不扩大清理范围
