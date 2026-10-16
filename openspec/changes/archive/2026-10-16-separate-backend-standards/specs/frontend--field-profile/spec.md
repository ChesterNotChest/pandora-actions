## MODIFIED Requirements

### Requirement: 提供修改本人密码入口
「我的」页面 SHALL 提供修改本人密码的入口，修改 SHALL 要求当前密码核验；成功 SHALL 提示已修改且不回显密码内容，失败 SHALL 保持原密码有效。页面 SHALL NOT 提供指定他人账号或代他人改密的入口。服务端合同见 `backend--user` 与 `backend--user`。

#### Scenario: 入口存在
- **WHEN** 用户进入「我的」
- **THEN** 存在修改本人密码的入口，且不出现可选择他人账号的字段

#### Scenario: 修改需核验当前密码
- **WHEN** 用户提交修改本人密码
- **THEN** 请求包含当前密码核验；核验失败时密码不变并给出失败提示

#### Scenario: 成功后旧密码失效
- **WHEN** 改密成功
- **THEN** 再次登录使用新密码，界面不回显密码内容
