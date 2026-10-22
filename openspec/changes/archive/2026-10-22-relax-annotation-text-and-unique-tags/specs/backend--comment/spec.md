## MODIFIED Requirements

### Requirement: 评论以目标和作者持久化
系统 SHALL 新增 `comment` 表，包含 `comment_id`、`comment`、`target_type`、`target_id`、`creator_id`、服务端不可变 `created_at` 和逻辑删除标志。`target_type` SHALL 仅接受 `TASK`、`JOURNAL`，标识 SHALL 指向已保存且未删除的目标。作者 SHALL 取自认证身份，不接受客户端指定或改写。正文 SHALL 为非空纯文本，去除首尾空白后按 UTF-16 码元限制为 1 至 1000000；不解析可执行 HTML。

#### Scenario: 保存真实作者
- **WHEN** 已登录用户为可见任务发表合法评论
- **THEN** 保存目标、正文、该用户身份与服务端创建时间，不因请求中伪造作者而变更归属

#### Scenario: 非法输入
- **WHEN** 目标类型未知、id 非正数、正文全为空白或超过 1000000 个 UTF-16 码元
- **THEN** 返回 `VALIDATION_FAILED`，不保存评论
