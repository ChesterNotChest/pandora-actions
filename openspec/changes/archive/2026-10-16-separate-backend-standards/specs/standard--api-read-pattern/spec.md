## MODIFIED Requirements

### Requirement: 列表与详情使用同一资源权限
集合读取与单对象读取 SHALL 使用同一资源的权限准则判定，SHALL NOT 以「列表先返回、客户端再隐藏」的方式处理无权对象。无权对象 SHALL NOT 出现在集合结果中，或该次集合请求整体被拒；单对象读取对无权对象 SHALL 拒绝，其对外结果按 `standard--backend-server-foundation` 的错误映射与「对象不存在」相区分。

#### Scenario: 无权对象不入列表
- **WHEN** 请求者按某资源的读取准则无权查看其中部分对象
- **THEN** 这些对象不出现在返回集合中，也不靠客户端隐藏

#### Scenario: 详情无权被拒
- **WHEN** 请求者读取一个存在但无权查看的对象
- **THEN** 请求被拒且不返回该对象内容，其错误语义与对象不存在相区分
