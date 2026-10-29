# Proposal

## Why

Q4 需要让员工拥有可替换的普通头像。当前 `app_user` 没有头像列，员工端「我的」只显示姓名首字，人员列表与人员详情也没有可复用的真实头像读取路径；若直接把上传路径或静态目录交给客户端，会绕过现有认证、用户可见权限与容器发布边界。仓库内尚无 `add-user-avatars` 变更记录，本变更补齐该 Q4 规格并作为唯一实施范围。

## What Changes

- `app_user` 增加服务端生成、可空的头像存储相对路径；新增头像写入/读取接口，不新增审核流程。
- 「我的」页点击现有头像即进入选图/上传，成功立即生效；不是仅在普通资料编辑表单里增加入口。
- 服务端只接受服务端生成的 storage 相对路径，客户端上传不接收任何路径；校验真实图片格式、体积与尺寸，重编码后落盘，拒绝穿越与伪 MIME。
- 头像读取必须使用既有认证凭据并服从用户详情相同的 `user:view` 权限；未设置或读取失败时保留姓名首字文字头像。
- 替换失败保留旧值；新文件写入与数据库更新失败互相补偿，旧文件只在数据库提交成功后清理。
- 共用头像组件接入「我的」、人员列表与人员详情已有槽位；统一走既有认证/TLS 传输层，不使用裸 `NetworkImage`。
- 头像存储 root 可配置，按部署环境隔离并持久化到发布目录之外；示例 env、部署脚本与备份/恢复文档说明权限与目录。
- 暂不生成 OpenAPI/generated Dart；等待 Q2 共享文件生成结束后由父代理统筹生成时机。

## Capabilities

### New Capabilities

无。头像行为分别属于既有用户、本人资料、人员详情、人员查找与容器部署能力。

### Modified Capabilities

- `backend--user`: 用户头像列、上传/读取合同、真实格式与尺寸校验、路径生成、权限、替换补偿与文字回退。
- `frontend--field-profile`: 点击「我的」现有头像选图上传、即时生效、失败保留旧头像、认证读取与文字回退。
- `frontend--field-person-calendar`: 人员详情已有头像槽复用统一头像读取，并服从服务端可见权限。
- `frontend--people-lookup`: 人员列表已有头像/人员标识槽复用统一头像读取，并保留文字回退。
- `standard--backend-containerized-deployment`: 头像持久化 root 可配置、dev/master 隔离、发布不清空及权限/备份恢复说明。

## Impact

- 后端：`User`、用户 DTO、头像 controller/service/storage、Flyway V38、用户 HTTP/存储/权限测试。
- 前端：`profile` 头像入口与上传、共享头像组件、人员列表/人员详情槽位、认证传输层扩展及组件测试。
- 部署：`application.yml`、`.env.example`、`Dockerfile`、`Jenkinsfile`、`deploy/init-ecs.sh` 与部署说明。
- 契约：与 Q2 初始标签接口合并后统一从实际 Springdoc 导出两份 OpenAPI 快照并生成 Dart 客户端，避免并发覆盖；头像二进制与 multipart 仍经共享认证传输层读取和上传。
