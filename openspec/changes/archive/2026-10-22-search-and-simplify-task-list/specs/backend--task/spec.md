## MODIFIED Requirements

### Requirement: 任务集合读取支持关键词过滤
`GET /api/tasks` SHALL 接受可选 `keyword`，并继续接受重复 `status`、`page`（默认 0）与 `size`（默认 20，1–100）。`keyword` SHALL 先 trim；空串 SHALL 等价于不搜索。非空时 SHALL 作为一个关键词，对任务 name、detail 及有效关联人的 realName、username 做 OR 匹配；匹配 SHALL 大小写不敏感、按字面量子串处理，`%` 与 `_` SHALL NOT 作为通配符。关联人匹配 SHALL 仅包含未移除的关联及启用账号，SHALL NOT 导致任务重复或绕过任务可见范围。创建人 SHALL NOT 单独成为搜索字段。

#### Scenario: 关键词跨名称与详情 OR
- **WHEN** 请求 `GET /api/tasks?keyword=alpha`
- **THEN** 名称、详情或有效关联人姓名/账号包含 alpha 的任务进入同一集合，同一任务命中多个字段只计一次

#### Scenario: 空关键词不搜索
- **WHEN** keyword 只有空白
- **THEN** 关键词按未提供处理，其它过滤条件照常生效

#### Scenario: 百分号与下划线按字面量
- **WHEN** keyword 为 `%` 或 `_`
- **THEN** 只匹配搜索字段中真的含有该字符的任务，不作为通配符

#### Scenario: 不搜索创建人姓名
- **WHEN** keyword 命中创建人姓名
- **THEN** 仅当名称、详情或有效关联人姓名/账号包含该文本时命中，不因创建人身份本身命中

#### Scenario: 关联人命中仍须符合权限与状态
- **WHEN** keyword 命中有效关联人姓名或账号
- **THEN** 仅返回当前用户有权查看且符合状态、日期条件的未删除任务，total 和分页来自同一集合，停用账号和已移除关联不参与匹配
