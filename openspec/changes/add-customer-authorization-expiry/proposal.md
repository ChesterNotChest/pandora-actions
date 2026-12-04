# Proposal

## Why

客户用户授权目前只有逻辑撤销（disabled_at），没有预约收回：授权一旦给出，只能等创始人手动撤销。需要为授权加入可编辑的收回时间，由后端在到期时自动销毁关系，并把"一个用户对同一客户至多一条授权、已分配只能编辑"固化为同一维护入口的明确行为。

## What Changes

- `customer_user` 增加 `revoke_at` 收回时间（DATETIME(3) NULL，可空表示未预约收回）：可设置、修改或清空；不得早于该行创建时间，允许早于当前编辑时刻（即保存已到期值）。
- `PUT /api/customers/{id}/users/{userId}` 请求体与授权视图增加 `revokeAt`；服务端按下界校验，静态/非法输入不写入。
- 后端新增到期自动销毁：定时任务分批物理删除"有效（disabled_at 为空）且 revoke_at 已到期"的关系行并记录审计；已逻辑撤销的行不参与自动销毁，保留撤销重授复用原行的既有语义。
- 重复授权防护沿用既有 pair 唯一键与锁后复用：同一客户同一用户至多一条关系，已分配用户只能编辑既有关系，不再出现第二条。
- APP 客户详情授权弹窗增加收回时间输入：时间选择器以该行创建时间为下界，禁用并标示不可选的日期区域并给出提示；表单静态校验失败不发起请求。

## Capabilities

### Modified Capabilities
- `backend--customer-user`：授权增加收回时间字段、下界校验与到期自动销毁，明确重复分配只能编辑。
- `frontend--field-customer-detail`：授权维护弹窗增加收回时间输入、不可选时间区域提示与已分配只能编辑的入口约束。

## Impact

后端：Flyway 迁移（V62 加列）、`CustomerUser` 实体、`CustomerUserService`/`CustomerUserRepository`、`CustomerDtos`、`CustomerController`、新增到期清理服务与配置项；OpenAPI 重新导出并再生成 Dart 客户端。前端：`customer_user_access_section` 弹窗与仓储封装、`PaperDateTimeField` 支持可选下界禁用区。不改变四项查看开关、逻辑撤销、重授复用原行与受控名单语义；不涉及管理端页面。
