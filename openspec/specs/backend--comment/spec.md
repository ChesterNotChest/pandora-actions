# backend--comment Specification

## Purpose

定义任务与个人日志共用的评论实体及其外部合同，包括目标类型、正文、作者、分页、发表和本人删除规则。评论的可见范围继承目标资源，独立于原文、任务状态与报告生成，不扩展目标的业务权限。

## Requirements

### Requirement: 评论以目标和作者持久化
系统 SHALL 新增 `comment` 表，包含 `comment_id`、`comment`、`target_type`、`target_id`、`creator_id`、服务端不可变 `created_at` 和逻辑删除标志。`target_type` SHALL 仅接受 `TASK`、`JOURNAL`，标识 SHALL 指向已保存且未删除的目标。作者 SHALL 取自认证身份，不接受客户端指定或改写。正文 SHALL 为非空纯文本，去除首尾空白后按 UTF-16 码元限制为 1 至 1000000；不解析可执行 HTML。

#### Scenario: 保存真实作者
- **WHEN** 已登录用户为可见任务发表合法评论
- **THEN** 保存目标、正文、该用户身份与服务端创建时间，不因请求中伪造作者而变更归属

#### Scenario: 非法输入
- **WHEN** 目标类型未知、id 非正数、正文全为空白或超过 1000000 个 UTF-16 码元
- **THEN** 返回 `VALIDATION_FAILED`，不保存评论

### Requirement: 评论权限继承目标查看且仅作者可删除
系统 SHALL 在每次列举、发表与删除评论时校验有效登录及目标当前查看权限；仅具有目标查看权限即可以发表，不要求目标编辑权限。历史日志和已关闭任务的正文不可编辑 SHALL NOT 阻止其可见用户评论。删除 SHALL 同时要求操作者是评论作者；管理员与创始人 SHALL NOT 删除他人评论。删除 SHALL 为逻辑删除，不提供编辑评论、回复、@ 或附件能力。

#### Scenario: 只读目标仍可讨论
- **WHEN** 用户可查看一条历史日志或已关闭任务但不能编辑原文
- **THEN** 可以读取和发表该目标的评论，原文与任务状态保持不变

#### Scenario: 高职位不能代删
- **WHEN** 管理员或创始人删除另一用户的评论
- **THEN** 返回 `FORBIDDEN`，评论不变

#### Scenario: 作者失去查看权限
- **WHEN** 作者已不再具备目标查看权限而尝试删除其评论
- **THEN** 请求被拒绝，不因作者身份泄漏目标或评论内容

### Requirement: 评论接口分页且不扩大目标可见范围
系统 SHALL 提供 `GET /api/comments?targetType=&targetId=&page=&size=`、`POST /api/comments` 和 `DELETE /api/comments/{commentId}`，复用统一响应和错误族。查询 SHALL 在目标权限校验后仅返回该目标未删除评论，按 `created_at` 升序、`comment_id` 升序稳定分页；默认 size 为 20，最大为 100。返回 SHALL 包含评论 id、正文、作者显示信息、创建时间及 `canDelete`，不得暴露作者的敏感资料。非法分页返回 400；未认证返回 401；无权目标返回既有资源权限错误；目标或评论不存在返回 404。本人对同一已删除评论重复删除 SHALL 成功且不恢复记录；其他用户仍被拒绝。

#### Scenario: 同号不同目标
- **WHEN** 任务 12 和日志 12 各有评论
- **THEN** 按类型和 id 的组合分开读取，total 和分页只计算本目标有效评论

#### Scenario: 目标不可用
- **WHEN** 用户请求已删除、不存在或无权查看目标的评论
- **THEN** 不返回评论列表或正文，不通过 total 泄漏数据

### Requirement: 评论操作与目标正文独立
发表评论或删除评论 SHALL NOT 改写任务、日志正文、日志业务日期、任务关联人或状态，不触发 AI 报告生成。目标删除后评论 SHALL 不再对外可读，目标按原合同恢复同一 id 时未删除评论可重新可见；评论删除状态不因目标恢复而取消。

#### Scenario: 日志评论不触发报告
- **WHEN** 用户在已保存日志发表一条评论
- **THEN** 仅保存评论，不再次保存日志或启动报告
