# standard--backend-containerized-deployment Specification

## Purpose
服务端的部署形态：单一容器同时承载接口与管理端产物、镜像不含构建工具链、配置经环境变量注入、内存受限运行、数据库不对公网暴露、数据持久化，以及容器的健康检查。

## Requirements
### Requirement: 单一容器承载服务端与管理端产物

服务端与管理端的 Web 产物 SHALL 部署于同一个容器。系统 SHALL NOT 为管理端单独部署静态资源服务。

管理端 Web 产物在构建期打进 jar（见 `bootstrap-scaffold` 决策 D2），因此服务端只有一个可部署单元。**这是架构约束，不是当前取舍**：拆出独立的前端容器会同时失去同源免 CORS、前后端版本天然一致、单镜像回滚三项性质。

#### Scenario: 全系统只有一个应用容器
- **WHEN** 检查运行中的应用容器
- **THEN** 存在且仅存在一个服务于本系统的应用容器，其中同时提供管理端页面与后端接口

#### Scenario: 不存在独立的前端静态资源服务
- **WHEN** 检查系统中是否部署了 nginx 或其它静态资源服务器来托管管理端
- **THEN** 不存在这样的服务

#### Scenario: 管理端与接口同源
- **WHEN** 从管理端页面发起接口请求
- **THEN** 请求与页面同源同端口，不触发跨域预检

### Requirement: 镜像不包含构建工具链

运行镜像 SHALL NOT 包含 Flutter SDK、JDK 编译工具链或构建工具。

镜像只装载已构建完成的 jar。构建发生在流水线上，不在镜像构建阶段 —— 这既缩小镜像，也避免每次构建重新拉取工具链。

#### Scenario: 镜像中不含构建工具
- **WHEN** 检查镜像内容
- **THEN** 不包含 Flutter、Dart、Maven、javac 等构建工具，仅含运行时

#### Scenario: 镜像中不含客户端源码
- **WHEN** 检查镜像内容
- **THEN** 不包含客户端工程源码；管理端产物仅以 jar 内静态资源的形式存在

#### Scenario: 构建上下文经过收敛
- **WHEN** 执行镜像构建
- **THEN** 发送给构建守护进程的上下文不包含客户端工程、依赖缓存与历史构建产物

### Requirement: 运行时配置经环境变量注入

镜像 SHALL NOT 内嵌任何环境相关的配置或凭据。数据库连接等配置 SHALL 在容器启动时经环境变量注入。

#### Scenario: 镜像中不含凭据
- **WHEN** 检查镜像内容
- **THEN** 不包含任何口令、密钥或环境相关的连接串

#### Scenario: 缺少必需配置时启动失败
- **WHEN** 启动容器时未提供数据库口令等必需的环境变量
- **THEN** 应用启动失败并给出明确原因，而不是以空值静默连接

#### Scenario: 同一镜像可用于不同环境
- **WHEN** 用同一镜像、不同环境变量分别在两个环境启动
- **THEN** 两者连接各自的数据库，无需重新构建镜像

### Requirement: 资源受限运行

应用容器 SHALL 设置内存上限，JVM 堆上限 SHALL 按容器上限而非宿主机内存计算。

部署目标的物理内存为 1.7 GB，且与应用之外的服务共享。若不设上限，JVM 会按宿主机内存计算堆大小，足以耗尽整机。

#### Scenario: 容器设置了内存上限
- **WHEN** 检查应用容器的启动参数
- **THEN** 存在显式的内存上限，且 JVM 堆上限按该值计算而非按宿主机内存

#### Scenario: 部署目标补充交换空间
- **WHEN** 检查部署目标的交换空间配置
- **THEN** 已启用交换空间，用于吸收内存尖峰

### Requirement: 数据库不对公网暴露

数据库容器 SHALL NOT 将端口发布到宿主机。应用 SHALL 通过容器网络以容器名访问数据库。

#### Scenario: 数据库端口未映射到宿主机
- **WHEN** 检查数据库容器的端口映射
- **THEN** 不存在将数据库端口映射到宿主机的配置

#### Scenario: 从公网无法访问数据库
- **WHEN** 从系统外部尝试连接部署目标的数据库端口
- **THEN** 连接失败

#### Scenario: 应用经容器网络访问数据库
- **WHEN** 检查应用的数据库连接配置
- **THEN** 主机名为数据库容器的名称，而非地址或宿主机的回环地址

### Requirement: 数据持久化

数据库数据 SHALL 存储于容器生命周期之外的持久化位置。

#### Scenario: 重建容器后数据仍在
- **WHEN** 删除并重新创建数据库容器后重新连接
- **THEN** 既有数据仍然存在

### Requirement: 容器健康检查

镜像 SHALL 声明健康检查，用于判断容器是否真正就绪。

#### Scenario: 镜像声明了健康检查
- **WHEN** 检查镜像定义
- **THEN** 存在健康检查指令，且检查目标为应用的存活端点

#### Scenario: 应用未就绪时容器标记为不健康
- **WHEN** 应用尚未完成启动或依赖不可用
- **THEN** 健康检查失败，容器状态为不健康

#### Scenario: 启动宽限期覆盖实际启动耗时
- **WHEN** 数据库已在应用开放前由独立迁移步骤完成迁移，应用需要数十秒初始化并就绪
- **THEN** 健康检查的启动宽限期足以覆盖应用初始化耗时，不会在就绪前误判为失败；不在应用启动中执行建表或改表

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

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 公共能力 | Epic | [71163317 &#91;非功能性需求&#93;公共基础与工程规范](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317) | 单一容器承载服务端与管理端产物、容器健康检查、数据库不对公网暴露、数据持久化、资源受限运行、运行时配置经环境变量注入、镜像不包含构建工具链 |
| 公共能力 | Feature | [71163416 容器化部署](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163416) | 单一容器承载服务端与管理端产物、容器健康检查、数据库不对公网暴露、数据持久化、资源受限运行、运行时配置经环境变量注入、镜像不包含构建工具链 |
| 公共能力 | Story | [71163417 单容器承载服务端与管理端 Web](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163417) | 单一容器承载服务端与管理端产物、镜像不包含构建工具链 |
| 公共能力 | Story | [71163418 运行时配置注入与资源受限](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163418) | 资源受限运行、运行时配置经环境变量注入 |
| 公共能力 | Story | [71163419 数据库不外露、数据持久化与健康检查](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163419) | 容器健康检查、数据库不对公网暴露、数据持久化 |
| 公共能力 | Story | [71305944 头像 OSS 存储配置与恢复](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71305944) | OSS 存储配置与环境隔离、OSS 容器接入、清退与恢复说明可执行 |
