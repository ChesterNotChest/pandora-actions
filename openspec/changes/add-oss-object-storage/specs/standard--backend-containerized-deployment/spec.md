# standard--backend-containerized-deployment Spec Delta

## REMOVED Requirements

### Requirement: 头像存储 root 可配置且跨发布持久化

**Reason**: 头像统一使用 OSS，现行本地目录、root 配置和 bind mount 全部退役。

**Migration**: 旧测试头像直接弃置；删除旧字段与配置，按下述 OSS 要求部署，不复制旧文件、不提供兼容或回退读取。

### Requirement: 头像目录权限、示例配置与备份恢复可执行

**Reason**: 不再维护本地头像目录权限及成对目录备份流程。

**Migration**: 现行文档和样例替换为 OSS 角色、配置及数据库/对象备份恢复；不保留旧部署入口，不重写历史归档。

## ADDED Requirements

### Requirement: OSS 存储配置与环境隔离

生产头像 SHALL 只存放于私有 OSS，以环境配置指定 Bucket、Region、前缀及内网 Endpoint 或内网解析选项。dev 与 master SHALL 使用不同 Bucket 或不重叠前缀；配置由各自部署环境注入且启动前检查隔离，不把实际位置或角色名写入源码、镜像或 Jenkinsfile。位置配置缺失及凭证不可用须明确失败。发布、重建容器和数据库业务变化 SHALL NOT 清空对象空间；不再依赖头像宿主目录与卷。

#### Scenario: 发布不丢对象头像
- **WHEN** 用户已上传 OSS 头像后重建镜像、删除并重建应用容器
- **THEN** 仍按数据库 Key 和环境配置读取原头像，不创建或挂载本地头像目录，不清空对象

#### Scenario: dev 与 master 隔离
- **WHEN** 配置或部署 dev 与 master
- **THEN** 各自访问不重叠的对象空间；配置成同一 Bucket 且前缀重叠时部署检查拒绝，不以同库共用测试数据继续

### Requirement: OSS 容器接入、清退与恢复说明可执行

部署 SHALL 验证应用容器内的角色临时凭证与真实 OSS 存取，而非仅验证宿主；容器元数据访问、私有 Bucket 权限与代理排除须正确配置。Dockerfile、Jenkins、初始化脚本、样例和现行说明 SHALL 移除 AVATAR_STORAGE_ROOT、旧头像 bind mount 及本地备份要求，改为外部 OSS 配置、角色和对象备份恢复说明。删除旧列后旧测试头像直接弃置，不留迁移工具或兼容读取；历史已执行迁移及归档文档不重写。

#### Scenario: 容器临时凭证与对象往返
- **WHEN** 候选应用容器使用部署角色访问专用验证前缀
- **THEN** 可上传、读取比对并删除验证对象，临时凭证和签名不出现在日志中；失败停止发布，不改为公开 Bucket、静态密钥或本地目录

#### Scenario: 旧列与挂载完全退役
- **WHEN** 在空库和含旧测试头像引用的数据库执行升级，再按新部署配置启动
- **THEN** 新列初始为 null、旧列不存在；镜像和容器无旧头像目录配置或挂载，用户其他资料保持，新上传使用 OSS

#### Scenario: 数据与对象共同恢复
- **WHEN** 根据现行部署说明演练备份恢复
- **THEN** 说明明确数据库 Key、OSS 对象及命名空间配置须对应恢复，数据库回滚前保留其引用所需对象，不要求恢复旧本地头像目录
