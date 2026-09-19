## Why

实训项目将「容器化部署」与「自动化流水线」列为可选加分项。本项目两个都已具备可行条件：ECS 已有 Docker，Jenkins 已有环境。

但更要紧的是**锁住部署形态**。管理端的 Web 产物是编译后打进 jar 的（见已归档的 `bootstrap-scaffold` 决策 D2），因此服务端只有一个可部署单元。这个结构一旦没写进规格，后来者——人或 Agent——看到「前端有静态产物」很可能会"顺手"加一个 nginx 容器，随之而来的是 CORS 配置、双镜像版本错配、回滚要协调两个 tag。

因此本次不仅实现，更要把「单容器」确立为**架构约束**。

### 环境事实（已实测）

| 项 | 实测值 |
|---|---|
| ECS 内存 | 1.7 GB（可用 1.1 GB） |
| ECS CPU | 2 核 |
| ECS 磁盘 | 40 GB（可用 34 GB） |
| ECS Swap | **0**（需补） |
| ECS Docker | 29.8.1 |
| Jenkins 环境 | 学校提供的容器，**未开放 DinD** |

`DinD 不可用`是本设计的关键约束：Jenkins 无法构建镜像，因此镜像改由部署目标构建。

## What Changes

- 新增 `Dockerfile`：仓库根，仅装载已构建好的 jar
- 新增 `.dockerignore`：把构建上下文收敛到 jar，避免每次上传整仓
- 新增 `Jenkinsfile`：仓库根，构建 → 测试 → 部署
- 新增 capability `containerized-deployment`：部署形态的架构约束
- 新增 capability `ci-pipeline`：流水线结构与凭据处理约定

### 明确的非目标

- **不做镜像仓库**：镜像在部署目标上构建，不存在「分发」需求，registry 是多余的。将来扩展到多机时再补
- **不实现数据库迁移的自动化**：Flyway 已在应用启动时执行，无需额外流水线步骤
- **不在 ECS 上构建**：ECS 仅 2 核 1.7GB，跑不动 Flutter 构建（峰值 2–4GB）。重活留在 Jenkins
- **不引入镜像扫描 / 签名**等生产级环节

## Capabilities

### New Capabilities

- `containerized-deployment`: 单容器部署形态的约束 —— 管理端产物与后端同镜像、镜像不含工具链、配置经环境变量注入、资源受限运行、数据库不对公网暴露、健康检查
- `ci-pipeline`: 流水线结构 —— 构建位置、构建顺序、镜像构建位置、凭据处理、失败阻断

### Modified Capabilities

无。本次为纯新增，不改变既有 capability 的行为。

## Impact

- **新增文件**：`Dockerfile`、`.dockerignore`、`Jenkinsfile`（均在仓库根）
- **新增平台依赖**：Jenkins（凭据两项：SSH 私钥、数据库口令）
- **ECS 需要一次初始化**：建 Docker 网络、起 MySQL 容器、补 swap
- **部署方式变更**：由「手动」变为「Jenkins 触发」，但手动路径仍然保留（首次部署与排障需要）

## 风险

| 风险 | 缓解 |
|---|---|
| ECS 无法从 Docker Hub 拉取基础镜像（本机已确认 Docker Hub 不可达） | 首次部署前验证；必要时从本机 `docker save` 后传输 |
| 1.7GB 内存跑 MySQL + 应用偏紧 | 补 2GB swap；两个容器均设内存上限 |
| Jenkins 容器资源未知，可能跑不动 Flutter 构建 | 实施前先手动冒烟测试（见 tasks 第 1 组） |
| 单一 ECS 无冗余，故障即服务中断 | 课程项目可接受，明确记录为非目标 |
