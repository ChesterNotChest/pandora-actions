# standard--backend-containerized-deployment Spec Delta

## REMOVED Requirements

### Requirement: 头像存储 root 可配置且跨发布持久化

**Reason**: 头像统一使用 OSS，现行本地目录、root 配置和 bind mount 全部退役。

**Migration**: 旧测试头像直接弃置；删除旧字段与配置，按下述 OSS 要求部署，不复制旧文件、不提供兼容或回退读取。

### Requirement: 头像目录权限、示例配置与备份恢复可执行

**Reason**: 不再维护本地头像目录权限及成对目录备份流程。

**Migration**: 现行文档和样例替换为 OSS 角色与配置；不保留旧部署入口，不重写历史归档。

## ADDED Requirements

### Requirement: OSS 存储配置与环境隔离

生产头像 SHALL 只存放于私有 OSS，以环境配置指定 Bucket、Region、前缀及内网 Endpoint 或内网解析选项。配置由部署环境注入，不把实际位置或角色名写入源码、镜像或 Jenkinsfile。位置配置缺失及凭证不可用须明确失败；不再依赖头像宿主目录与卷。

#### Scenario: 外部配置决定 OSS 位置与角色凭证
- **WHEN** 部署环境注入私有 Bucket、Region、前缀、内网访问选项及角色凭证配置后启动应用
- **THEN** 头像使用这些配置访问 OSS，无需头像宿主目录与卷；位置配置缺失或凭证不可用时明确失败

### Requirement: OSS 容器接入、清退与恢复说明可执行
Dockerfile、Jenkins、初始化脚本和样例 SHALL 移除 AVATAR_STORAGE_ROOT、旧头像 bind mount 及本地存储入口，改为外部 OSS 配置与角色。应用代码测试配置和无代理环境变量；不在本轮新增候选容器或云端写入验收流程。删除旧列后旧测试头像直接弃置，不留迁移工具或兼容读取。
#### Scenario: 旧列与挂载完全退役
- **WHEN** 在空库和含旧测试头像引用的数据库执行升级，再按新部署配置启动
- **THEN** 新列初始为 null、旧列不存在；镜像和容器无旧头像目录配置或挂载，用户其他资料保持，新上传使用 OSS
