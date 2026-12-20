# Spec Delta

## ADDED Requirements

### Requirement: 新增员工必须与首份劳动合同原子创建

管理员人员新增入口 `POST /api/users` SHALL 要求请求携带必填 `contract` 对象，含 `contractNo`、`termType`、`signedOn`、`startsOn`、`endsOn`（固定期限必填）、`salary`（新合同人民币月薪必填且大于 0）与待入职 `uploadReceipt`。缺少/非法合同字段或月薪、凭据缺失/过期/非本人/非待入职范围、对象已被清理或与凭据不符 MUST 返回 HTTP 400 `VALIDATION_FAILED`（合同字段定位 `contract.<字段>`，凭据/对象定位 `contract.uploadReceipt`），不创建用户、合同、成功审计或引用对象。合法请求 SHALL 在同一数据库事务一次提交人员、首份合同及两条成功审计；事务 SHALL 以上传管理员用户行锁与待入职清理互斥，锁覆盖到提交/回滚并在锁内复核对象存在且匹配；任一步失败 MUST 整体回滚，不留孤立人员/合同/半写审计。仅管理员可调用，默认员工、唯一性/重复证件提示、一次性初始密码与响应形状不变。

#### Scenario: 合法人员与首份合同原子创建

- **WHEN** 管理员通过 `POST /api/users` 提交合法人员字段、合法首份合同字段与本人未过期待入职上传凭据
- **THEN** 返回 HTTP 200 与既有一次性初始密码交付形状；恰好新增一名默认员工与一份首份合同，合同字段（含规范化月薪）与上传对象关联一致，写入 `USER_CREATE` 与 `EMPLOYEE_CONTRACT_CREATE` 成功审计，凭据与密码不出现在后续读取

#### Scenario: 缺合同或合同非法整单拒绝

- **WHEN** 管理员向 `POST /api/users` 提交缺少 `contract`、缺少或非法合同编号/期限/日期/月薪，或凭据缺失、过期、跨管理员、非待入职范围
- **THEN** 返回 HTTP 400 `VALIDATION_FAILED` 并定位相应 `contract.<字段>` 或 `contract.uploadReceipt`，不新增用户、合同或成功审计，已上传对象保持未引用供清理；人员字段原有错误仍按既有字段返回

#### Scenario: 冲突或审计失败整体回滚

- **WHEN** 创建时登录名或身份证号已存在、合同对象已被引用、合同保存失败或任一成功审计写入失败
- **THEN** 人员与首份合同均不提交，审计不留下半写成功记录，响应沿用既有冲突或错误映射；重复身份证在岗/离职提示保持不变，已上传对象保持未引用

#### Scenario: 同凭据并发或复用仅成功一次

- **WHEN** 两个请求并发或先后使用同一待入职上传凭据创建员工与首份合同，或同一凭据用于不同人员字段
- **THEN** 最多创建一个用户与一份引用该对象的合同，其余请求整单回滚并返回冲突或字段/凭据错误，不产生重复用户、重复合同或第二个引用

### Requirement: 注册初始化与既有人员路径不受首合同约束

首次管理员注册初始化 `POST /api/admin/auth/setup`、既有人员资料编辑 `PUT /api/users/{userId}`、复职 `POST /api/users/{userId}/restore`、离职与密码重置 SHALL 保持原有请求/响应、权限与校验行为，MUST NOT 要求合同上传、合同创建或受首份合同原子创建改造影响；首合同约束仅作用于管理员人员新增入口 `POST /api/users` 及管理端新增人员表单路径。首次管理员初始化仍建立管理员账号并交付既有初始化结果，既有人员编辑/复职的校验与一次性口令契约不变。

#### Scenario: 首次管理员注册初始化无需合同

- **WHEN** 部署环境尚无管理员并调用 `POST /api/admin/auth/setup` 完成首次管理员注册
- **THEN** 既有初始化流程创建管理员并返回既有结果，不需要合同上传凭据或首份合同，不触发 `POST /api/users` 的首合同校验，不产生合同记录

#### Scenario: 既有资料编辑与复职无需合同

- **WHEN** 管理员调用 `PUT /api/users/{userId}` 更新既有人员资料，或调用 `POST /api/users/{userId}/restore` 复职已离职人员
- **THEN** 请求与响应契约、权限校验、字段校验与既有行为保持不变，不要求 `contract` 字段、不创建合同、不写入 `EMPLOYEE_CONTRACT_CREATE` 审计，也不因缺少合同被视为非法请求

## MODIFIED Requirements

### Requirement: 不存在用户只空锁且不泄露存在性

目标不存在时端口 SHALL 按空锁处理，不创建记录、不泄露存在性，随后仍由既有授权与存在性判定返回 `FORBIDDEN` 或 `NOT_FOUND`。人员录入在提交事务建立新行；待入职创建首份合同时，为与待入职附件清理互斥，SHALL 通过同一用户生命周期锁端口锁定上传管理员已有用户行，锁覆盖到提交或回滚，新员工 `userId` 在该提交事务建立新行时生成；目标不存在时仍按空锁与既有返回处理。

#### Scenario: 不存在用户只空锁

- **WHEN** 生命周期写入口指向不存在的用户
- **THEN** 锁影响 0 行，不创建用户；随后按既有规则返回 `NOT_FOUND`，不以锁结果泄露存在性
