# Spec Delta

## MODIFIED Requirements

### Requirement: 评论以目标和作者持久化

评论记录 SHALL 仅追加与读取，包含 comment_id、comment、target_type、target_id、creator_id 和服务端不可变 created_at。target_type 仅接受 TASK、JOURNAL；target_id 按类型编码：TASK 为规范 UUID，JOURNAL 为无前导零十进制字符串。目标必须已保存且当前可见；作者取自认证身份，不接受客户端改写。正文 SHALL 为 trim 后 1 至 1000000 UTF-16 码元的纯文本，不执行 HTML。实体 SHALL 不可变，不提供编辑、删除、停用或恢复方法。历史 disabled 列 SHALL 仅作不可写的旧数据过滤标记，无设置方法，不构成新评论的逻辑删除能力，不自动恢复或清理历史记录。

#### Scenario: 保存真实作者
- **WHEN** 已登录用户为可见任务或日志发表合法评论
- **THEN** 保存目标类型与对应格式的 target_id、正文、认证用户与服务端创建时间，不接受伪造作者或删除标记

#### Scenario: 非法输入
- **WHEN** 目标类型未知、TASK 目标不是规范 UUID、JOURNAL 目标不是正整数或正文全为空白/超过 1000000 个 UTF-16 码元
- **THEN** 返回 400 VALIDATION_FAILED，不保存评论；合法 UUID 但目标不存在/不可见按既有 404/403 语义拒绝

#### Scenario: 历史已删除记录不恢复
- **WHEN** 升级后读取包含旧 disabled 记录的评论目标
- **THEN** 旧记录继续不对外可见，新评论仅追加，不提供设置旧标记、恢复或清理旧评论的方法
