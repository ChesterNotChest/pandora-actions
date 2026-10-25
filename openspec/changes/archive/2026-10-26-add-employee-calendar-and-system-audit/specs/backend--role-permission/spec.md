## ADDED Requirements

### Requirement: 操作审计资源只读且仅管理员可查看
权限矩阵 SHALL 在既有资源之外增加只读资源 `audt`（操作审计），只配置 `view`：管理员 `mng:view:audt`，创始、部门老总、团队长与员工均为 `stp:view:audt`。操作审计不提供增改业务，`edit` 一律按既有缺省拦截处理。该配置 SHALL NOT 改变其他资源的矩阵，也 SHALL NOT 因管理端登录开放而放行非管理员。

| 职位 | 操作审计 看 |
|---|---|
| 管理 | 完全放行 |
| 创始 | 拦截 |
| 老总 | 拦截 |
| 队长 | 拦截 |
| 员工 | 拦截 |

#### Scenario: 管理员读取审计
- **WHEN** 职位为管理员的用户请求操作审计列表
- **THEN** 按 `mng:view:audt` 放行，并仍执行该接口自身的日期、分页与字段约束

#### Scenario: 非管理员被拒
- **WHEN** 创始、部门老总、团队长或员工请求操作审计列表
- **THEN** 返回 `FORBIDDEN`，不返回任何审计记录或记录数量

#### Scenario: 无审计写入口
- **WHEN** 检查操作审计的资源操作与接口
- **THEN** 只有查看，不存在增改或删除入口；未配置的 `edit` 按现有缺省拦截

## RENAMED Requirements

- FROM: `### Requirement: 资源后缀覆盖七类资源`
- TO: `### Requirement: 资源后缀覆盖八类资源`

## MODIFIED Requirements

### Requirement: 资源后缀覆盖八类资源
权限实体的后缀 SHALL 取 `user`、`task`、`dept`、`team`、`jrnl`、`airp`、`goal`、`audt` 之一，共八类资源；其中 `audt` 为只读操作审计资源，`jrnl` 仍指个人日志。新增后缀 SHALL NOT 改变既有资源后缀的含义或历史配置。

#### Scenario: 后缀取值
- **WHEN** 解析任一权限实体
- **THEN** 其后缀属于上述八类资源之一；`audt` 只用于操作审计查看

#### Scenario: 既有后缀含义不变
- **WHEN** 解析 `hie:edit:task`、`slf:edit:jrnl` 或任一既有权限实体
- **THEN** 仍分别表示任务增改、本人日志增改等原语义，不因新增 `audt` 改变

#### Scenario: 审计后缀可解析
- **WHEN** 解析 `mng:view:audt`
- **THEN** 得到完全放行、查看、操作审计三段语义，并仅用于只读审计读取
