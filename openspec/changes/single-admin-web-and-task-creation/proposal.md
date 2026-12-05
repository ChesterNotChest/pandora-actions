# Proposal

## Why

当前管理员新建任务仍可能进入人工审核，Web 准入也向所有有效职位开放。部署需要由授权使用者在首次进入管理端时设置自己的管理员账户，并在设置完成后收敛为一个管理员。

## What Changes

- 管理员合法新建的任务直接进入进行中。
- BREAKING：Web 只允许当前在职管理员进入，既有失权 Web 会话也会被拒。
- BREAKING：升级后的管理端自动弹出一次性管理员注册。持有内部固定设置码的使用者填写新账号资料，成功后旧管理员全部降为员工并保留历史。开发与部署使用相同设置码，无需环境配置。
- Web 侧栏提供本人改密入口。

## Capabilities

### Modified Capabilities

- `backend--task`：管理员创建免审。
- `backend--notification`：即时结果与待处理请求。
- `backend--user`：一次性注册、原子切换管理员与凭据校验顺序。
- `backend--role-permission`：Web 准入及会话重查。
- `frontend--admin-shell`：首次注册、登录拦截与本人改密。

## Impact

影响后端任务创建、通知、用户迁移和认证，以及 Web 登录与侧栏。
