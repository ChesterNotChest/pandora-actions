# Spec Delta

## MODIFIED Requirements

### Requirement: 报告输入识别日志正文与引用上下文

系统 SHALL 在模型输入中区分已保存正文与引用任务。有效 v2 尾注 SHALL 对齐 JournalContentCodec 的版本标记、两个 LF、UTF-16 正文长度、仅正文 SHA-256 及无填充 base64url JSON 引用数组，不接受尾随空白；引用数组元素 SHALL 为规范任务 UUID 字符串。引用标识 SHALL 按报告持有者查看权限读取当前任务，不采信客户端快照。最多读取前 20 个唯一 UUID，字段仅含名称、状态和 ISO UTC 起止时间，不含详情/创建者/关联人。served/unavailable/invalidOrDuplicate/truncated 仅安全日志；只有 FORBIDDEN/NOT_FOUND 视为不可用，其他错误终止。系统 SHALL NOT 为此改写日志。

#### Scenario: 有效正文和引用可读
- **GIVEN** 含中文或 emoji 正文及有效 v2 尾注，引用任务当前可见且引用数组为规范 UUID
- **WHEN** 组装模型上下文
- **THEN** 使用现有 Dart 编码器的中文/emoji/CRLF fixtures，模型得到逐字正文及白名单内当前任务字段，不得到 base64 尾注、快照、任务详情、创建者或关联人；无日志写入

#### Scenario: 无权限或不可用引用不泄露
- **GIVEN** 引用含重复、非 UUID/旧数字 ID、不可见或已删除任务
- **WHEN** 组装上下文
- **THEN** 重复与非 UUID 计入 invalidOrDuplicate，不可见/已删除计入 unavailable，超出上限计入 truncated；计数仅在安全日志提供，不泄露不可见任务内容；普通旧正文及损坏 length/hash/base64 保持完整原文且零查询/零写入；非 403/404 异常向上失败且不调用模型
