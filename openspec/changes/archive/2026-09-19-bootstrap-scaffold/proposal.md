## Why

Pandora Actions 的需求文档目前只有 PPT，部门分析尚未返回，业务形态还不明确。此刻直接做业务功能会把猜测固化成代码；但等需求落地时再从零搭脚手架，又会把工期压在需求分析之后。所以现在只做**领域无关**的基础设施：管道先铺好，业务留白。

前提事实：这是 ToB 项目，每个员工手机装一个 App（员工端），另有一个 Web 管理后台。服务端技术选型已定为 Java Spring Boot。iOS 不在合同范围内。

## What Changes

**仓库结构**

- **BREAKING** `pandora_management/` 重命名为 `pandora_server/`，并删除其中空的 `backend/`、`frontend/` 两级目录（`frontend/` 已无存在必要，`backend/` 随之失去区分作用）
- 新增根目录 `.gitignore`，覆盖 Dart / Java / npm 三套工具链与 IDE、OS 产物

**客户端（`pandora_actions/`，Flutter）**

- 调整为**两个入口、两套产物**，共享 `lib/core/`：
  - `lib/main_field.dart` → 员工端，构建 Android APK
  - `lib/main_admin.dart` → 管理端，构建 Web 产物
- 管理端 Web 产物由服务端托管于 `http://<host>:<port>/admins`，支持 SPA 深链回退
- 员工端产物不含管理端代码
- 补 `README.md`，明确说明**管理端 UI 也在本工程内**（避免日后去 `pandora_server/` 找页面）

**服务端（`pandora_server/`，Spring Boot，从零新建）**

- MVC 分层布局：`src/` 下 `controller`、`services`、`repositories`、`schema`、`tests` **平级**，不采用 Maven 标准的 `src/main` + `src/test`（需在 `pom.xml` 中显式配置 `sourceDirectory` / `testSourceDirectory`）
- `schema/` 存放数据实体与 DTO
- 数据访问层使用 **Spring Data JPA**
- MySQL 接入基础设施：连接池、分环境配置（dev / test / prod）、schema 演进方案
- 统一响应体 + 全局异常处理
- 健康检查端点

**契约**

- 集成 springdoc-openapi，导出 `openapi.json` 作为员工端与管理端**唯一**的接口真相来源
- 建立从 `openapi.json` 生成两端客户端的机制（此项只立机制，接口内容随需求增长）

### 明确的非目标

本次**不做**：任何业务实体、工作流 / 审批流引擎、动态表单、报表、细粒度权限模型、iOS 支持、员工端与管理端的实际业务页面。

## Capabilities

### New Capabilities

- `repo-layout`: 仓库的目录结构、命名约定与版本控制忽略规则
- `client-entrypoints`: Flutter 工程的双入口结构、两套产物各自的构建命令与内容边界，以及共享代码的组织方式
- `admin-web-hosting`: 管理端 Web 产物在 `/admins` 路径下的托管与路由行为（含 SPA 深链回退）
- `server-foundation`: Spring Boot 服务的分层目录结构、统一响应体、全局异常处理与健康检查
- `data-access`: MySQL 连接、连接池、分环境配置与数据库 schema 演进
- `api-contract`: OpenAPI 契约的生成、导出与两端消费机制
- `self-contained-build`: 构建产物不依赖运行时外部网络的架构约束（渲染引擎本地化、中文字体内嵌、CI 校验）。**这是约束而非优化项** —— 违反会导致应用在目标部署环境中不可用

### Modified Capabilities

无。`openspec/specs/` 当前为空，本次是首批 capability。

## Impact

- **仓库结构**：`pandora_management/` → `pandora_server/`；新增根 `.gitignore`。仓库当前 **0 commit**，此变更为零成本，是建立结构约定的唯一窗口期
- **新增工具链**：Java + Maven/Gradle（此前只有 Dart），CI 需相应扩展
- **本地环境依赖**：需要可用的 MySQL 实例
- **Flutter 依赖**：需引入路由、HTTP 客户端、安全存储等基础依赖
- **构建产物**：一个 Flutter 工程产出两类产物（APK + Web），部署管线需区分
- **契约耦合**：`openapi.json` 生成失败会同时阻塞两端，需纳入 CI 校验

## 风险

- **Flutter Web 能否胜任管理后台未经验证**：表格、浏览器原生查找（Ctrl+F）、首屏体积、路由深链均为已知短板。建议在实施本变更的同时做一次技术验证，用真实数据规模的表格原型检验；若结论为否，本提案的 `admin-web-hosting` 与 `client-entrypoints` 两个 capability 需要重新设计
- **Maven 非标准布局**：`src/` 直接承载源码、`tests` 与 `controller` 平级，需要 `pom.xml` 与 IDE 手工配置，且偏离多数 Spring 项目的默认预期，新人上手会有一次性摩擦
