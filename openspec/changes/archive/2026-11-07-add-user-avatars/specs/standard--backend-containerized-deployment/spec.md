# Spec Delta

## ADDED Requirements

### Requirement: 头像存储 root 可配置且跨发布持久化

头像存储 root SHALL 通过部署环境配置（`AVATAR_STORAGE_ROOT` / `pandora.avatar.storage-root`），不得写死在源码或镜像层。生产容器 SHALL 将宿主持久化目录挂载到容器 root；该目录 SHALL 位于 Jenkins 工作区与发布产物目录之外，SHALL NOT 随镜像重建、`docker rm`、发布或回滚被清空、替换或删除。

同一宿主上的 dev 与 master SHALL 使用互不相同的目录（例如 `/srv/pandora/avatars/dev` 与 `/srv/pandora/avatars/master`），不得共用头像文件。部署脚本可以创建目录，但 SHALL NOT 对已有头像目录执行递归删除；无权访问或不可写时 SHALL 明确失败，不得静默退回临时目录。

#### Scenario: 发布不丢头像
- **WHEN** Jenkins 重新构建镜像并替换应用容器
- **THEN** 宿主头像目录保持原样，重启后既有头像仍可读取

#### Scenario: dev/master 隔离
- **WHEN** dev 与 master 部署在同一宿主
- **THEN** 两者挂载不同头像目录，互不读写对方文件

#### Scenario: 目录不可写
- **WHEN** 配置的 root 不存在、不可创建或运行用户无写权限
- **THEN** 上传明确失败并保留旧头像，服务不静默改用工作区或临时目录

### Requirement: 头像目录权限、示例配置与备份恢复可执行

示例 env SHALL 说明 `AVATAR_STORAGE_ROOT`；初始化/部署脚本 SHALL 以应用运行 uid/gid 创建并收紧目录权限，且保留既有目录。部署文档 SHALL 给出数据库与头像目录一起备份、恢复目录权限后再启动的步骤，并说明头像路径记录在数据库中、只备份其中一侧会造成不一致。

#### Scenario: 首次部署创建目录
- **WHEN** 目标宿主尚无头像目录
- **THEN** 脚本创建对应环境目录并设置应用可写、其他用户不可读写的权限，随后容器挂载成功

#### Scenario: 重复部署
- **WHEN** 目标宿主已有头像文件
- **THEN** 脚本与流水线保留目录和文件，不递归删除、不改写已有文件内容

#### Scenario: 备份与恢复
- **WHEN** 运维备份或恢复头像
- **THEN** 文档要求同时备份数据库与头像目录；恢复时先还原目录与属主权限，再启动应用，避免数据库路径与文件不一致
