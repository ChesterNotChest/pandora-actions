# backend--comment Specification

## Purpose

定义任务与个人日志共用的评论实体及其外部合同，包括目标类型、正文、作者、分页、发表及所有评论不可删除的规则。评论的可见范围继承目标资源，独立于原文、任务状态与报告生成，不扩展目标的业务权限。

## Requirements

### Requirement: 评论以目标和作者持久化
评论记录 SHALL 仅追加与读取，包含 comment_id、comment、target_type、target_id、creator_id 和服务端不可变 created_at。target_type 仅接受 TASK、JOURNAL，目标必须已保存且当前可见；作者取自认证身份，不接受客户端改写。正文 SHALL 为 trim 后 1 至 1000000 UTF-16 码元的纯文本，不执行 HTML。实体 SHALL 不可变，不提供编辑、删除、停用或恢复方法。历史 disabled 列 SHALL 仅作不可写的旧数据过滤标记，无设置方法，不构成新评论的逻辑删除能力，不自动恢复或清理历史记录。

#### Scenario: 保存真实作者
- **WHEN** 已登录用户为可见任务或日志发表合法评论
- **THEN** 保存目标、正文、认证用户与服务端创建时间，不接受伪造作者或删除标记

#### Scenario: 非法输入
- **WHEN** 目标类型未知、id 非正数、正文全为空白或超过 1000000 个 UTF-16 码元
- **THEN** 返回 VALIDATION_FAILED，不保存评论

#### Scenario: 历史已删除记录不恢复
- **WHEN** 升级后读取包含旧 disabled 记录的评论目标
- **THEN** 旧记录继续不对外可见，新评论仅追加，不提供设置旧标记、恢复或清理旧评论的方法

### Requirement: 评论权限继承目标查看且评论不可删除
每次列举和发表 SHALL 校验有效登录及目标当前查看权限，不要求编辑目标资格。历史日志与已关闭任务的只读状态 SHALL NOT 阻止有查看资格用户讨论。所有任务和日志评论 SHALL 不可删除，作者本人、管理员和创始人均无删除能力；系统 SHALL 不提供物理删除、逻辑删除、停用、恢复或兼容回退方法。评论不提供编辑、回复、@ 或附件。

#### Scenario: 只读目标仍可讨论
- **WHEN** 用户可查看历史日志或已关闭任务但不能编辑原文
- **THEN** 可以读取与发表评论，原文及任务状态保持不变，评论不存在删除操作

#### Scenario: 高职位不能代删
- **WHEN** 管理员或创始人检查评论操作或尝试调用旧删除地址
- **THEN** 不存在删除入口或删除路由，不以保留返回 FORBIDDEN 的旧接口替代移除能力

#### Scenario: 作者失去查看权限
- **WHEN** 评论作者失去目标查看资格后请求读取或发表
- **THEN** 按当前目标权限拒绝，不泄漏内容；无论有无查看资格，作者均不具有删除方法

### Requirement: 评论接口分页且不扩大目标可见范围
系统 SHALL 仅提供 GET /api/comments?targetType=&targetId=&page=&size= 和 POST /api/comments。SHALL 移除 DELETE /api/comments/{commentId}，不保留拒绝式占位、旧客户端回退或其他删除端点。响应包含评论 id、正文、作者显示信息、创建时间，不包含 canDelete 或任何删除能力字段。分页按 created_at、comment_id 升序，默认 size=20、最大100；先校验目标权限后分页计数，不泄漏总数或敏感作者资料。非法分页返回400，未认证401，无权沿用目标错误，不存在目标404。

#### Scenario: 同号不同目标
- **WHEN** 任务12和日志12各有评论
- **THEN** 按类型和目标id分别读取、计数和稳定分页，旧版已删除评论不计入

#### Scenario: 目标不可用
- **WHEN** 用户请求不存在或无权目标的评论
- **THEN** 不返回列表或正文，不通过 total 泄漏数据

#### Scenario: 删除契约完全不存在
- **WHEN** 检查派生 OpenAPI、生成客户端、业务端口、控制器和服务仓储实体
- **THEN** 不存在评论删除接口或方法，不返回 canDelete；旧地址不映射到任何评论处理器

### Requirement: 评论操作与目标正文独立
发表评论 SHALL NOT 改写任务、日志正文、业务日期、关联人或状态，不触发 AI 报告。目标不可见只影响评论读取资格，SHALL NOT 级联删除、停用或修改评论。目标按自身合法规则恢复同一id后，原本有效的评论可重新可见；不因此恢复旧版已经删除的评论。

#### Scenario: 日志评论不触发报告
- **WHEN** 用户在已保存日志发表评论
- **THEN** 仅追加评论，不再次保存日志或启动报告

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 评论 | Epic | [71302923 任务与日志评论](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71302923) | 评论以目标和作者持久化、评论权限继承目标查看且评论不可删除、评论接口分页且不扩大目标可见范围、评论操作与目标正文独立 |
| 评论 | Feature | [71302924 评论保存、读取与界面](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71302924) | 评论以目标和作者持久化、评论权限继承目标查看且评论不可删除、评论接口分页且不扩大目标可见范围、评论操作与目标正文独立 |
| 评论 | Story | [71302925 评论持久化、权限与分页](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71302925) | 评论以目标和作者持久化、评论权限继承目标查看且评论不可删除、评论接口分页且不扩大目标可见范围 |
| 评论 | Story | [71302926 任务与日志评论交互](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71302926) | 评论操作与目标正文独立 |
