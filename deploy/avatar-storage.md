# 头像持久化、权限与备份

头像文件不进入镜像、不进入数据库 BLOB，也不放在 Jenkins 工作区或发布产物目录内。数据库 `app_user.avatar_path` 只保存服务端生成的相对路径（`avatars/{userId}/{uuid}.png`）；文件实体保存在可配置的 storage root 下。

## 目录与环境

| 环境 | 宿主目录 | 容器内 `AVATAR_STORAGE_ROOT` |
|---|---|---|
| dev | `/srv/pandora/avatars/dev` | `/var/lib/pandora/avatars` |
| master | `/srv/pandora/avatars/master` | `/var/lib/pandora/avatars` |

- 本地开发默认 `./storage`（已加入 `.gitignore`），可用 `AVATAR_STORAGE_ROOT` 覆盖。
- 容器镜像默认 `AVATAR_STORAGE_ROOT=/var/lib/pandora/avatars`；`Dockerfile` 只创建目录，不声明匿名卷。
- 仓库 Jenkinsfile 按 `BRANCH_NAME` 选择 `dev` 或 `master` 子目录，再 bind mount 到容器。正式单流水线任务未提供 `BRANCH_NAME` 时默认 master；显式分支名不是 `master`/`main` 时使用 dev。独立内联 dev 任务也必须显式挂载 dev 目录，不能以仓库 Jenkinsfile 已更新代替其配置更新。
- 发布、回滚、重建镜像和 `docker rm -f` 都不得删除这两个目录。部署脚本只执行 `mkdir -p`、`chown`、`chmod`，没有递归删除。

## 首次初始化

```bash
ssh root@<ecs> 'bash -s' < deploy/init-ecs.sh
```

脚本会创建：

```text
/srv/pandora/avatars/dev
/srv/pandora/avatars/master
```

并设置属主/权限为 `100:101`（与 Dockerfile 的 `pandora` 用户一致）和 `700`。手工创建时同样处理：

```bash
install -d -o 100 -g 101 -m 700 /srv/pandora/avatars/dev
install -d -o 100 -g 101 -m 700 /srv/pandora/avatars/master
```

若目录不可写，应用启动或上传会明确失败，不会静默改用工作区或临时目录。已有目录重复执行脚本只校正目录本身的属主权限，不修改文件内容。

## 示例环境变量

```dotenv
# 本地开发
AVATAR_STORAGE_ROOT=./storage

# 生产容器（由 Jenkins 固定注入；宿主目录通过 -v 挂载）
AVATAR_STORAGE_ROOT=/var/lib/pandora/avatars
```

`AVATAR_STORAGE_ROOT` 只决定文件根目录，不改变数据库中的相对路径。

## 独立内联 dev 任务的部署接线

依据 `openspec/changes/archive/2026-10-20-recover-interrupted-report-attempts/verification.md`，dev 使用 Jenkins 内联流水线与独立 `deploy-release.sh`，不会自动读取仓库 `Jenkinsfile` 的新启动参数。仓库 `Jenkinsfile` 的补丁因此只随读取它的正式流水线生效；正式任务未注入 `BRANCH_NAME` 时按 master 目录，显式 `dev` 分支才使用 dev 目录。不能以仓库 Jenkinsfile 已更新代替 dev 任务配置更新。

该任务的应用部署命令须先在 dev 宿主创建目录，并在既有 `docker run` 中增加以下两个参数；本变更未直接修改远端任务配置。

```bash
install -d -o 100 -g 101 -m 700 /srv/pandora/avatars/dev
# 加入既有 docker run 参数，保留原有网络、证书、数据库等配置：
# -e AVATAR_STORAGE_ROOT=/var/lib/pandora/avatars
# -v /srv/pandora/avatars/dev:/var/lib/pandora/avatars
```

首次发布包含头像功能的版本前应完成此接线。没有 bind mount 时，文件只存在于应用容器中，替换容器后不会保留，不能称为已完成持久化部署。

## 备份

数据库和头像目录必须成对备份。只备份数据库会导致恢复后 `avatar_path` 指向不存在的文件；只备份头像则会丢失引用它的用户行。

```bash
# 数据库（沿用现有备份口径）
docker exec pandora-mysql mysqldump -uroot -p"$(cat /opt/pandora/.db-password)" \
  pandora_1_0_0 | gzip > /opt/pandora/backups/db-$(date +%F).sql.gz

# 头像（两个环境一起）
tar -C /srv/pandora/avatars -czf /opt/pandora/backups/avatars-$(date +%F).tar.gz dev master
```

建议先停应用或在上传低峰执行，使数据库 dump 与文件 tar 尽量对应同一时点。备份文件不要写进 `/opt/pandora/pandora_server/target` 或 Jenkins 工作区。

## 恢复

1. 恢复数据库到目标版本（Flyway 会校验 schema）；确认 `app_user.avatar_path` 指向的相对路径存在。
2. 恢复头像目录到 `/srv/pandora/avatars/<env>`，不要先清空目标目录再依赖应用重建。
3. 校正属主与权限：

```bash
chown -R 100:101 /srv/pandora/avatars/dev
chmod -R u=rwX,g=,o= /srv/pandora/avatars/dev
```

`master` 同理。随后再启动应用容器。若只恢复一边，应视为未完成恢复，不要宣称头像已恢复。

## 发布检查

- `docker inspect pandora` 中存在 `/srv/pandora/avatars/<env> -> /var/lib/pandora/avatars` 的 bind mount。
- 重启前后同一头像 URL 仍返回图片；上传新头像后旧文件被清理、数据库路径指向新文件。
- 日志中没有头像目录不可写、路径越界或旧文件清理异常。
