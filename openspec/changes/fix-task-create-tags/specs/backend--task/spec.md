# Spec Delta

## ADDED Requirements

### Requirement: 创建任务可原子写入初始标签

创建任务请求 SHALL 接受可选 `initialTagIds`：仅引用当前有效标签，重复标识 SHALL 按首次出现保序去重；缺省或空数组 SHALL 表示不选标签。标签校验、任务写入与有序标记关系 SHALL 在同一事务内完成，任一失败 SHALL 整体回滚，不产生无标签任务或悬空关系，也不要求客户端在创建成功后再调用标记接口。初始标签 SHALL NOT 授予标签定义管理权限，也 SHALL NOT 放宽任务创建权限。

#### Scenario: 选中已有标签随创建保存并保序

- **GIVEN** 用户有任务创建权限，标签 A、B 均为有效标签
- **WHEN** 用户创建任务并提交 `initialTagIds=[B, A]`
- **THEN** 创建响应与随后读取均按 B、A 返回标签，任务首标签颜色由 B 决定，任务与两条标记关系同时存在

#### Scenario: 重复标识去重且保持首次出现顺序

- **GIVEN** 用户提交 `initialTagIds=[B, A, B]`
- **WHEN** 服务端校验并写入初始标签
- **THEN** 只建立 B、A 两条有效关系，顺序为 B、A，不因重复标识报错或重排

#### Scenario: 未选标签不建立关系

- **WHEN** 创建任务省略 `initialTagIds` 或提交空数组
- **THEN** 任务按既有规则创建成功，不建立任何标签关系，也不读取或创建标签定义

#### Scenario: 未知或停用标签整体失败

- **GIVEN** 用户选择的标签不存在、已停用或标识不是正整数
- **WHEN** 用户提交创建任务请求
- **THEN** 返回 `VALIDATION_FAILED` 并定位 `initialTagIds`，任务与标记关系都不写入

#### Scenario: 创建权限不因初始标签放宽

- **GIVEN** 用户没有任务创建权限
- **WHEN** 用户携带有效 `initialTagIds` 请求创建任务
- **THEN** 仍返回 `FORBIDDEN`，不创建任务、不建立标记关系，也不以标签目录可读代替创建授权

#### Scenario: 标签写入失败不留半写任务

- **GIVEN** 任务行已写入，但标记关系持久化失败
- **WHEN** 创建事务提交
- **THEN** 整次创建回滚，任务、关联人与标记关系都不留下，客户端得到真实失败而不是创建成功
