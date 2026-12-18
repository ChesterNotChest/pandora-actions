# backend--customer-task Specification

## Purpose

客户任务关系独立于任务内容审核保存，仅为已有任务和客户提供明确连接；绑定与解绑必须同时具备任务维护资格和本人的客户授权，查看也必须满足各资源当前权限的交集。

## Requirements

### Requirement: 绑定解绑直接生效且双重核验

customer_task SHALL 保存 id、customer_id、task_id、bound_by、bound_at；每客户任务唯一。绑定和解绑均 SHALL 使用普通任务 getter 与当前 task edit，并核验本人有效 customer_user，包括创始人。解绑写 disabled_at 保留事实。重复绑定/解绑幂等；解绑后重绑复用原行、清 disabled_at 并更新 bound_by/bound_at，仍须双重资格；不得改任务内容、状态、轮次、负责人或追加任务内容版本，不发审核通知。

#### Scenario: 负责人绑定后不重审
- **WHEN** 有客户关联的任务当前负责人绑定再解绑客户
- **THEN** 关系立即变化，任务状态、审核验收轮次、负责人及版本数保持不变

#### Scenario: 审核人和缺关联的创始人被拒
- **WHEN** 任务审核人没有 task edit，或创始人有 task edit 但无该客户关联
- **THEN** 两者均不能绑定或解绑；创始人的客户 mng 不绕过本条关系前提

#### Scenario: 重复调用与只读任务
- **WHEN** 重复绑定解绑，或对已完成、待验收不可编辑及归档任务操作
- **THEN** 重复合法操作只保留一条逻辑关系；只读任务拒绝且不走管理员归档 getter

### Requirement: 任务客户查看不扩大资格

任务详情客户集合 SHALL 先核验当前 task view，再取有效 customer_task 与本人有效 customer_user 的交集，并按 bool 裁剪字段；任务审核资格不授予客户权。创始人的客户目录 mng 不取消任务内的显式客户用户关系前提。撤销客户关系不修改任务关系或补通知，普通读取无写入。

#### Scenario: 审核人看任务不看客户
- **WHEN** 当前审核人可看任务但没有客户用户关系
- **THEN** 任务仍可读取与按资格审核；客户集合不含该客户及名称、数量提示

#### Scenario: 任务与客户双侧失权
- **WHEN** 分别撤销 task view 或客户用户关系后请求任务客户列表
- **THEN** 前者整项拒绝，后者成功返回过滤集合；不补关系、不改审核事实

#### Scenario: 绑定与撤销并发
- **WHEN** 负责人绑定客户与创始人撤销该客户授权并发提交
- **THEN** 按锁后事实串行决定；不能在撤销已先提交后继续用旧授权成功绑定

### Requirement: 关系候选与分页排序明确

客户用户目录 SHALL 以 userId ASC,id ASC 稳定分页；任务候选与任务客户集合按客户名称 ASC,客户id ASC。task-candidates 的 keyword trim 后最多128码点，空白不限制，超限返回 VALIDATION_FAILED(keyword)。权限过滤在分页和count前完成；任务已绑定候选可标记关联态但不扩大候选范围。

#### Scenario: 解绑后重绑保留唯一行
- **WHEN** 合法操作者绑定、解绑再绑定同一客户任务，并并发重放最后绑定
- **THEN** 复用原关系主键、仅实际重绑更新绑定事实与清失效时间；不重复记录、不改任务版本和审核事实

#### Scenario: 分页补序与候选输入边界
- **WHEN** 同名客户与相同展示名用户跨页，候选keyword为128与129码点
- **THEN** 分页按规定id补序且total一致；128可查询，129字段错误不执行候选查询

### Requirement: 创建任务前候选只取本人客户授权

创建任务前的客户候选 SHALL 通过独立查询读取，不要求已存在任务标识，也不得借用既有按 `taskId` 的任务候选接口。候选范围 SHALL 只以当前操作者本人有效 `customer_user` 关系为入口，创始人、管理员也不得使用客户管理范围、组织范围或全量客户目录；操作者没有任务创建资格时 SHALL 拒绝查询。关键词 SHALL 在 trim 后按字面包含匹配，最多 128 码点；空白不限制，超限返回 `VALIDATION_FAILED(keyword)`。分页 SHALL 在权限过滤后执行，按客户名称 ASC、客户 id ASC，每页不超过 100；该查询 MUST NOT 写客户、任务或关系事实。

#### Scenario: 创始人只得到本人关联客户
- **WHEN** 创始人调用创建前客户候选查询
- **THEN** 仅返回其本人有效 `customer_user` 关系内的客户，不返回全量客户目录或客户管理范围内的其他客户

#### Scenario: 普通创建人只得到本人关联客户
- **WHEN** 有任务创建资格的普通员工调用创建前客户候选查询
- **THEN** 仅返回其本人有效 `customer_user` 关系内的客户，不因组织层级、任务审核资格或客户管理权限扩大范围

#### Scenario: 无创建资格不返回候选
- **WHEN** 没有有效部门归属的普通人员或其他不具备任务创建资格的操作者调用该查询
- **THEN** 返回 `FORBIDDEN`，不返回客户名称、总数或其他客户摘要；客户端不能以候选查询证明创建资格

#### Scenario: 分页、排序与关键词边界
- **WHEN** 同一授权集合中同名客户跨页，或关键词为 128、129 码点
- **THEN** 分页按客户名称 ASC、客户 id ASC 稳定补序且 total 与本人授权集合一致；128 码点 trim 后查询，129 码点返回 `VALIDATION_FAILED(keyword)` 且不执行候选查询

#### Scenario: 候选查询无写入
- **WHEN** 读取创建前客户候选或翻页
- **THEN** 不建立 `customer_task` 关系，不修改任务、客户或授权事实，也不发审核或客户通知

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 客户任务关系 | Epic | [71310336 客户任务关联与授权](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71310336) | 绑定解绑直接生效且双重核验、任务客户查看不扩大资格、关系候选与分页排序明确 |
| 客户任务关系 | Feature | [71310337 任务客户关系与访问](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71310337) | 绑定解绑直接生效且双重核验、任务客户查看不扩大资格、关系候选与分页排序明确 |
| 客户任务关系 | Story | [71310338 客户任务绑定解绑与双重资格](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71310338) | 绑定解绑直接生效且双重核验 |
| 客户任务关系 | Story | [71310339 任务客户查看与授权候选分页](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71310339) | 任务客户查看不扩大资格、关系候选与分页排序明确 |
