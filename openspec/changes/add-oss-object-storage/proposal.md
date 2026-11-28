# Proposal

## Why

头像目前直接依赖服务器本地目录，无法复用已经验证可用的 ECS 角色与 OSS 内网访问能力。本次将文件存取统一到 OSS，并明确公共存储与各业务 Service 的职责，供后续文件功能直接复用。

## What Changes

- 在 `services/shared/oss/` 提供公共对象写入、读取、删除能力；受限分页枚举仅供无引用对象清理使用，不开放文件浏览业务。
- 各上传入口的 Service 独立负责真实文件类型、大小、业务内容、权限和对象归属校验；公共 OSS 层只处理存取、元数据和存储错误。
- Bucket、Region、内网 Endpoint、环境前缀、凭证来源及请求预算通过部署配置提供，不在源码写实际域名、账号、角色名或 Bucket。
- **BREAKING**：删除 `app_user.avatar_path`，增加可空 `avatar_object_key`，旧测试头像直接弃置；不复制旧文件，不双读、不双写、不保留旧字段或本地回退。
- 保持本人头像入口、图片归一化、认证读取、权限、版本 URL 与响应形状；补齐对象写入失败、数据库回滚、提交结果不明及进程退出后的补偿清理。
- 删除头像本地存储实现、目录配置、容器挂载与旧部署说明，使用 ECS RAM 角色和私有 Bucket；不新增 File 表、文件 Repo 或通用附件业务。

## Capabilities

### New Capabilities

- `standard--backend-object-storage`：共享对象存储契约、配置、凭证、错误分类及资源使用边界。

### Modified Capabilities

- `backend--user`：头像对象引用、Service 文件校验职责、认证读取、替换与补偿清理。
- `standard--backend-containerized-deployment`：OSS 环境隔离、容器凭证接入和本地头像存储清退。

## Impact

- 后端：`AvatarService`、`UserModule` 头像辅助类、`User`、用户列表投影及相关构造调用；新增 `services/shared/oss/`，测试分别归 `tests/shared/oss/` 与 `tests/UserTest/`。
- 数据库：追加破坏性 Flyway 变更，直接删除旧列、新列初始为空；既有已执行迁移不重写。用户的其他业务数据不删除。
- 部署：Maven OSS/凭证依赖、`application.yml`、Dockerfile、Jenkinsfile、ECS 初始化、环境样例与部署说明及其既有测试。
- API：继续使用 `/api/profile/avatar`、`/api/users/{userId}/avatar` 和 `avatarUrl`，不暴露 OSS Key、直链或通用存取端点。
- 本 change 只编制计划；不修改代码、不运行数据库变更、不删除云端对象或宿主目录。
