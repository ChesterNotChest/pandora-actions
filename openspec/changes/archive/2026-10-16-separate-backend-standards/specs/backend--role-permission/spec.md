## MODIFIED Requirements

### Requirement: 权限不足的拒绝不通过错误细节枚举无权对象
权限判定为拒绝时，服务端 SHALL 返回「已认证但无权限」的语义，并按 `standard--api-read-pattern` 与「对象不存在」相区分；集合读取 SHALL 只返回放行对象，或该次集合请求整体被拒，SHALL NOT 通过逐对象的错误细节示意哪些对象存在或无权。

无权限 message SHALL 统一，SHALL NOT 包含目标对象的存在性、名称、数量或归属等可用于枚举的差异。未认证（凭据失败）与已知授权操作的动作权限不足（已认证但无权）SHALL 保持可区分的语义（见 `backend--user` 与 `standard--backend-server-foundation` 的 `UNAUTHENTICATED` 与 `FORBIDDEN`），SHALL NOT 混同。

#### Scenario: 无权不枚举对象
- **WHEN** 请求者对多个对象执行同一无权操作
- **THEN** 只得到统一的无权限结果，不通过逐对象错误细节暴露哪些对象存在或归谁所有

#### Scenario: 认证与授权可区分
- **WHEN** 分别以无效凭据与有效凭据但无权请求同一操作
- **THEN** 前者返回 `UNAUTHENTICATED`，后者返回 `FORBIDDEN`，两者 code 不同

#### Scenario: 集合只含放行对象
- **WHEN** 请求者按读取准则只能查看部分对象
- **THEN** 集合结果不含无权对象，也不以错误细节列出被隐藏对象的标识
