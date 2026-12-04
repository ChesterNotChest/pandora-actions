# Proposal

## Why

当前管理员新建任务仍可能进入人工审核，Web 准入也向所有有效职位开放。部署需要一个管理员账号上限，同时让管理员能在 Web 自行改密。

## What Changes

- 管理员合法新建的任务直接进入进行中。
- BREAKING：Web 只允许当前在职管理员进入，既有失权 Web 会话也会被拒。
- BREAKING：管理员账号最多一个，历史重复按业务审计记录清理并保留历史。
- Web 侧栏提供本人改密入口。

## Capabilities

### Modified Capabilities

- `backend--task`：管理员创建免审。
- `backend--notification`：即时结果与待处理请求。
- `backend--user`：管理员唯一与凭据校验顺序。
- `backend--role-permission`：Web 准入及会话重查。
- `frontend--admin-shell`：登录拦截与本人改密。

## Impact

影响后端任务创建、通知、用户迁移和认证，以及 Web 登录与侧栏。
