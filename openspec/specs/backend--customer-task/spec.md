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
