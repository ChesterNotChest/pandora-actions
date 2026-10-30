# Decisions

- **D1 一列只存相对路径**：`app_user.avatar_path VARCHAR(255) NULL` 保存形如 `avatars/{userId}/{uuid}.png` 的服务端相对路径。客户端上传只发文件，不能提交路径、文件名或 MIME；响应只返回受控的 `avatarUrl` 版本入口，不返回磁盘路径。读取时 `resolve` + `normalize` 后必须仍位于配置 root 内，越界按不存在处理。
- **D2 只放开本人头像写入**：上传入口固定为当前登录用户（`POST /api/profile/avatar`），`/api/profile` 不接收目标 id；不新增管理员代他人上传的入口。读取继续走 `user:view` 权限矩阵，与用户详情同源，不扩大管理员管辖。
- **D3 认证取图，不用裸 `NetworkImage`**：前端经共享 `BackendApi`/TLS 客户端带 Bearer 拉取字节，再用 `Image.memory` 呈现；共享头像组件按用户 id 缓存，上传成功写回缓存并递增刷新标记。失败/未设置回退姓名首字，不把 403/404 当成一张图片。
- **D4 真实格式 + 重编码**：上限 2 MiB；只接受 ImageIO 能识别且真实格式为 PNG/JPEG 的文件；读取头部尺寸后拒绝小于 16×16 或大于 4096×4096/16MP 的图，再解码缩放到最长边 512 并统一重编码为 PNG。忽略客户端 `Content-Type` 与扩展名，剥离元数据，防伪 MIME、解压炸弹与超大图。
- **D5 路径与文件补偿**：先写同目录临时文件，`atomic move` 到服务端 UUID 文件名；随后在用户行锁与数据库事务内更新 `avatar_path`。事务回滚时删除新文件；提交后删除旧文件，删除失败只记日志不回滚。写新文件或数据库更新失败时旧值/旧文件保持不变。迁移失败、重启或并发上传不会改变旧路径。
- **D6 提交后清旧**：使用 Spring 事务同步 `afterCommit` 删除旧文件、`afterCompletion != COMMITTED` 删除新文件；不在 `save` 返回后立即删除旧文件，避免提交失败时丢失旧头像。
- **D7 前端即时生效**：点击「我的」现有头像即可选图；客户端先校验 2 MiB 与 PNG/JPEG 文件头，显示本地预览并立即上传。成功后刷新头像缓存；失败保留上传前头像、展示可重试错误，不进入任何审核态，也不要求走资料编辑表单。
- **D8 部署隔离**：容器内默认 root `/var/lib/pandora/avatars`；宿主机按环境使用 `/srv/pandora/avatars/dev` 与 `/srv/pandora/avatars/master`，通过 `AVATAR_STORAGE_ROOT` 覆盖。宿主目录由初始化脚本创建并赋予运行 uid 可写权限；Jenkins 仅 `mkdir -p` 与挂载，不 `rm -rf`、不随镜像重建清空。备份需同时覆盖数据库与头像目录，恢复时先恢复目录、保持属主权限，再启动服务。
- **D9 契约统一生成**：Q2 源码完成后统一从实际 Springdoc 导出契约并生成 Dart，保留 `initialTagIds`、头像上传/读取端点与 `avatarUrl` 字段。头像二进制及 multipart 保留共享认证传输实现，不为使用生成客户端而丢失图片字节或认证/TLS 边界。
- **D10 样式与无障碍**：统一头像组件保持圆形、姓名首字回退、`Semantics(label: '头像')` 与可点击提示；「我的」头像有「更换头像」语义提示，上传中禁用重复点击，成功/失败用既有提示样式。
