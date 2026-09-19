## Context

`E:\AI\pandora-actions` 是 git 已初始化但 **0 commit** 的绿地仓库。当前内容全部是脚手架模板：`pandora_actions/` 是 `flutter create` 的默认计数器 Demo，`pandora_management/` 下只有两个空目录。

产品形态（已知部分）：ToB，每个员工手机装一个 App（员工端），另有一个 Web 管理后台。服务端定为 Java Spring Boot。iOS 不在合同内。

需求侧约束：需求文档目前只有 PPT，部门分析未返回。**本设计中的一切都不能依赖业务假设** —— 凡是形状由业务决定的抽象，一律留白。

## Goals / Non-Goals

**Goals:**

- 建立仓库结构、命名与忽略规则，使其在需求落地前就稳定
- Flutter 工程具备「一个代码库、两套产物」的骨架，两个入口都能跑起来
- Spring Boot 服务端从零搭出可运行的分层骨架，接上 MySQL
- 建立 OpenAPI 契约机制，让两端从第一天起就有唯一接口真相来源
- 全部工作**领域无关**：需求返回后可直接往里填业务，不需要返工

**Non-Goals:**

- 任何业务实体、页面、接口
- 工作流 / 审批流引擎、动态表单、报表引擎
- 细粒度权限模型（RBAC 的具体粒度依赖业务，现在定必错）
- 认证的完整实现（本次只搭骨架，方案细节见 Open Questions）
- iOS 支持
- 生产部署与运维（CI/CD 的具体形态待定）

## Decisions

### D1. 一个 Flutter 工程，两个入口，两套产物

```
pandora_actions/lib/
├── core/                  共享：网络层、认证状态、路由、主题、安全存储
├── field/                 员工端功能
├── admin/                 管理端功能
├── main_field.dart        入口 A
└── main_admin.dart        入口 B
```

构建命令：

```bash
flutter build apk -t lib/main_field.dart            # 员工端
flutter build web -t lib/main_admin.dart --base-href=/admins/   # 管理端
```

**为什么不用「一个 app + 运行时角色判断」**：那会把管理端路由和逻辑打进员工手机上的 APK —— 包体变大、可被逆向看到管理端结构，且服务端必须做极严的鉴权兜底。多入口是 Flutter 的原生能力，成本几乎为零。

**为什么不用「两个 Flutter 工程 + 共享 package」**：三套 pubspec、两套 CI、共享包还要独立发版。对本项目规模是净负担。

**代价**：`pandora_actions` 这个名字现在同时覆盖员工端和管理端。产品是一个（Pandora Actions）两个面，名字成立，但需在 README 中写明管理端 UI 也在本工程内。

### D2. 管理端 Web 产物由 Spring Boot 托管于 `/admins`

```
flutter build web --base-href=/admins/
        │
        ▼
pandora_actions/build/web/
        │  构建产物拷贝（不提交版本库）
        ▼
pandora_server/src/main/resources/static/admins/
        │
        ▼
http://<host>:<port>/admins    ← 与管理端 API 同源同端口
```

**为什么不用 nginx 单独托管**：同源同端口意味着**不需要 CORS 配置**，也不需要 cookie/token 的跨域策略。对一个内部管理后台，这省掉一整类问题。将来若有独立部署需求再拆，成本不高。

**为什么用 path 路由（而非 hash 路由）**：管理后台的地址常被复制粘贴分享（"你看一下 /admins/orders/123"）。hash 路由会变成 `/admins/#/orders/123`，丑且易被截断。代价是需要服务端做 SPA 深链回退。

**关键耦合**：`--base-href` 的值必须与服务端挂载路径**完全一致**。这是一处容易断裂的隐性依赖，实施时应在两端各留一处注释互相指认。

### D3. 服务端目录：`src/<项目包>/` 下五个平级目录

```
pandora_server/
├── src/
│   └── com/pandora/server/     ← 「src/实际项目」中的实际项目
│       ├── controller/
│       ├── services/
│       ├── repositories/
│       ├── schema/             数据实体与 DTO
│       └── tests/              ← 与 controller 平级
└── pom.xml
```

`pom.xml` 需显式配置（否则 Maven 找不到源码）：

```xml
<build>
  <sourceDirectory>src</sourceDirectory>
  <testSourceDirectory>src/com/pandora/server/tests</testSourceDirectory>
</build>
```

**关于「直接 src/实际项目」的解释**：Java 的包必须挂在基础包下，不能把 `controller` 做成顶层包。因此「实际项目」= `com/pandora/server`，五层目录挂在它下面 —— 这样既满足 `tests` 与 `controller` 平级、又不破坏 Java 的包命名惯例。**如果这不是你的本意，请指出，此处是可改的。**

**已知代价**（两条，都请知情后再确认）：

1. **偏离 Maven 约定**。Spring Initializr 不会生成这种布局，多数 Spring 项目也不是这样。新人、IDE、部分工具会预期 `src/main/java`，需要在 `pom.xml` 和 IDEA 里手工标记源码根。
2. **测试类与其被测类不同包**。`com.pandora.server.tests.controller.UserControllerTest` 与 `com.pandora.server.controller.UserController` 不在同一个包，**包级私有（package-private）成员的访问权限会丢失**。现代 Spring 代码普遍用 `public` + 构造器注入，实际影响很小；但若将来确实需要，可用 `ReflectionTestUtils` 或调整该测试的位置绕过。

### D4. 数据访问用 Spring Data JPA

**理由**：`repositories` 是 Spring Data 的原生词汇，与方法命名查询契合；实体加注解即可起步，脚手架阶段成本最低。

**已知短板**：报表类、多表关联的复杂 SQL 用 JPQL / Criteria 写会别扭。**如果部门需求返回后大量出现报表查询**，届时再引入 MyBatis 处理那一部分即可 —— 届时是**增量**，不是重写。

### D5. schema 演进用 Flyway，`ddl-auto` 锁死为 validate

```yaml
spring:
  jpa:
    hibernate:
      ddl-auto: validate    # 绝不用 update/create
  flyway:
    enabled: true
```

**理由**：`ddl-auto: update` 在生产环境是经典事故源 —— 它会悄悄改表、改不了就跳过、且没有回滚。Flyway 用一个依赖 + 一个配置行换来「表结构变更进代码评审、可回溯、可重放」。对一个要交付给客户的项目，这是最低限度的负责。

**代价**：改表必须写迁移脚本，不能靠改实体自动生效。

### D6. 契约先行：`openapi.json` 是两端唯一的接口真相来源

```
pandora_server  ──springdoc──▶  openapi.json
                                     │
                     ┌───────────────┴───────────────┐
                     ▼                               ▼
            员工端 Dart 客户端              管理端 Dart 客户端
```

- 服务端集成 springdoc-openapi，构建时导出 `openapi.json` 并提交版本库（让契约变更在 diff 中可见）
- 两端**从契约生成** API 客户端代码，不手写 DTO
- 契约生成纳入 CI 校验：生成失败 → 两端同时被阻塞，这是**刻意**的，防止漂移

**理由**：手写两套 DTO 的漂移不是「可能发生」，是「必然发生」。且本项目两端同语言（Dart），生成一份即可复用，边际成本极低。

**候选工具**（实施时确认版本与维护状态）：服务端 `springdoc-openapi-starter-webmvc-ui`；Dart 侧 `swagger_dart_code_generator`（纯 Dart，走 build_runner）或 `openapi_generator`（需 Java，本项目已有 Java 工具链）。

### D7. 分环境配置

`application.yml` + `application-{dev,test,prod}.yml`，通过 `spring.profiles.active` 切换。**数据库口令、密钥一律走环境变量，不提交版本库。**

## Risks / Trade-offs

| 风险 | 缓解 |
|---|---|
| ~~**Flutter Web 无法胜任管理后台**~~ | **已由 spike 验证**（见「技术验证结论」）：核心能力通过，但发现两项外部 CDN 依赖与 Ctrl+F 不可用。D1/D2 维持。剩余未覆盖项见该节末表 |
| Maven 非标准布局带来工具链摩擦 | 已在 D3 列明代价。`pom.xml` 与 IDEA 配置一次到位，并在 README 记录 |
| 测试与被测类不同包，失去包级私有访问 | 已评估为低影响（见 D3）。若实际受阻再局部调整 |
| `/admins` 的 base-href 与服务端挂载路径不一致 | 两端各留指认注释；实施任务中列为显式验收项 |
| 契约生成阻塞两端 | 刻意设计。但需在 CI 中给出清晰的失败信息，说明是契约本身有问题还是生成器配置有问题 |
| 0 commit 窗口期一旦错过，结构调整成本陡增 | 重命名与目录清理列为**第一批**任务，在首次 commit 之前完成 |
| Flutter `master` channel 可能引入上游破坏性变更 | 建议切至 stable 或 beta。属独立议题，不阻塞本变更 |

## 技术验证结论（spike 实测）

**验证环境**：Flutter 3.48.0-1.0.pre-739（master channel）/ Dart 3.14.0 / go_router 18.0.1。
**验证对象**：2000 行 × 8 列的工单表，含列筛选、表头排序、行内编辑、横向滚动、`SelectionArea`、路径路由与深层路由。

### 结论 1：中文默认显示豆腐块 —— **严重，必须内嵌字体**

默认构建下，页面首帧的中文全部渲染为豆腐块（□□□），数秒后从 `fonts.gstatic.com` 下载约 17–18 个 Noto Sans SC 分片才重绘为正常文字。

- **根因**：Flutter Web 不内嵌 CJK 字体；遇到字体未覆盖的字符时，运行时向 Google Fonts 请求回退字体。
- **影响**：中国网络环境或隔离内网下，Google Fonts 不可达 → **中文永久显示豆腐块**。对本项目即管理后台完全不可用。
- **解法**：内嵌中文字体并在主题中指定 `fontFamily`。实测内嵌 `NotoSansSC-VF.ttf` 后，字体请求归零、渲染正常。
- **代价**：字体文件 17MB（见结论 4）。

### 结论 2：CanvasKit 默认从 Google CDN 加载 —— **严重**

`flutter_bootstrap.js` 中：

```js
e.engineRevision && !e.useLocalCanvasKit ? "https://www.gstatic.com/flutter-canvaskit" : ...
```

默认 `useLocalCanvasKit = false`，即**渲染引擎本身从 Google CDN 加载**（实测 7MB）。

- **解法**：构建时加 `--no-web-resources-cdn`（该 flag 默认为 on，需显式关闭）。
- **实测**：切换后 `www.gstatic.com` 的请求完全消失。

### 结论 3：两项措施叠加后，外部依赖归零 ✅

同时应用结论 1 与结论 2 后实测：

```
externalRequestCount: 0    externalHosts: {}
```

应用完全自包含，可在无外网的隔离内网中运行。**这两项是本变更之外新发现的前置条件，必须写入实现。**

### 结论 4：全本地化的首屏体积代价 —— **显著**

| 项 | CDN 模式 | 全本地模式 |
|---|---|---|
| 首屏传输总量 | ~3 MB | **25.4 MB** |
| 其中字体 | 0（按需下载分片） | **17.0 MB（占 68%）** |
| 其中 canvaskit.wasm | 0（走 CDN） | 5.2 MB |
| 其中 main.dart.js | 2.4 MB | 2.4 MB |

内网千兆 LAN 下约 2 秒可接受；若经慢速 VPN 或跨地域访问，可能达数十秒。

- **优化方向**：字体**子集化**（只保留实际用到的字形）可将 17MB 降至数百 KB 量级，是最主要的一处优化。需评估工具链与"字形随业务增长而遗漏"的风险。

### 结论 5：浏览器原生 Ctrl+F 不可用 —— **确认，且无解**

DOM 层面的判定性证据：

```
domInnerTextLength: 0
visibleTextFoundInDom: { 工单管理: false, 杭州云栖网络: false,
                         WO-2026-000001: false, 待处理: false }
fltSemanticsNodes: 0        ← 语义树默认不构建
```

页面上肉眼可见的**全部文字都不存在于 DOM**，渲染结果落在 canvas 上。因此浏览器查找从原理上无法命中，任何浏览器扩展、划词翻译、自动化测试工具同样无法访问页面文字。

- HTML renderer（真 DOM）已在 Flutter 3.29 移除，**没有退回真 DOM 的选项**。
- **业务影响**：管理后台的用户无法用 Ctrl+F 在表格里查找单号或客户名。对以表格查询为主的日常使用，这是高频痛点。
- **缓解**：必须在应用内自建搜索/筛选能力（本 spike 的列筛选即属此类）。此项应作为管理端的功能要求，而非可选项。

### 结论 6：路径路由与深层链接 —— **通过** ✅

`usePathUrlStrategy()` + `go_router` 组合实测：

- 直接访问 `http://localhost:8899/spike/orders/WO-2026-000042` → 正确渲染，路径参数解析正确
- 地址栏为干净的 `/spike/orders/...`，**无 `#`**
- 服务端 SPA 回退生效（未匹配路径返回入口页，静态资源不受影响）

设计决策 **D2 维持不变**。

### 结论 7：渲染性能与内存 —— 可接受

2000 行虚拟滚动滚动流畅，无可见卡顿；JS 堆占用 38–70MB；2000 行表格首次渲染无阻塞。

### 未覆盖项（需人工或后续验证）

| 项 | 说明 |
|---|---|
| 整天连续使用的主观体验 | 无法自动化，需人在真实工作中使用一天 |
| 文本选择、复制粘贴、右键菜单的逐项体验 | 仅做了原理性判定（canvas 渲染），未逐项实测 |
| 远大于 2000 行的规模 | 未测 1 万行以上的表现 |
| 服务端 SPA 回退的 Spring Boot 落地 | 本次由 Node 原型验证，Spring 侧待第 8 组实现 |
| 字体子集化的具体工具链 | 未验证 |

### 对本变更的影响

- **D1（双入口）、D2（/admins 托管 + 路径路由）：维持不变**，spike 未推翻任何原有决策。
- **新增前置条件**（原本不在计划内，现必须纳入实现）：
  1. 管理端与员工端构建均需 `--no-web-resources-cdn`
  2. 必须内嵌中文字体（两端都需要，员工端离线场景同样受影响）
  3. 字体子集化策略待定（见 Open Questions）
- **新增功能要求**：管理端必须在应用内提供搜索/筛选能力，以弥补 Ctrl+F 不可用。

## 部署与 CI

### 部署拓扑：**一个容器，不是两个**

「前后端容器化」这个说法来自 React + Java 的常见组合，但**不适用于本项目**：

```
   员工手机              ┌──────────────────────────────────────┐
   ──────────────────▶  │  pandora_actions (Flutter)           │
                        │  → Android APK，分发给手机            │
                        │  → 不经容器                           │
                        └──────────────────────────────────────┘

   管理员浏览器          ┌──────────────────────────────────────┐
   ──────────────────▶  │  pandora_server 容器                  │
                        │  ├── Java 后端逻辑                    │
                        │  └── /admins ← 管理端 Web 产物        │
                        │       （构建期打进 jar，非独立部署）   │
                        └──────────────────────────────────────┘
```

管理端的 Web 产物**不是**独立部署的 —— 它在构建期被拷贝进
`pandora_server/src/resources/static/admins/`，随 jar 一起打包
（决策 D2）。因此管理侧只有一个可部署单元。

**拆成两个容器会失去三样东西**（都是 D2 刻意换来的）：

| 拆开后失去的 | 原因 |
|---|---|
| 同源同端口，无需 CORS | 两个容器意味着两个源，要配 CORS、处理预检、协调 cookie 策略 |
| 前后端版本永不错配 | 同一镜像内的产物天然同版本；拆开后要处理「前端新、后端旧」 |
| 单镜像回滚 | 回滚只需换一个 tag；拆开后需协调两个镜像的版本组合 |

**什么情况下才值得拆**：管理端需要独立扩缩容（走 CDN、多实例分发），
或前后端发布节奏显著不同。对内部管理后台，两条都不成立。

### 镜像构建：多阶段，但**不在镜像内构建 Flutter**

```
Jenkins agent（已装 Flutter SDK 与 JDK 17）
   │
   ├─ 1. scripts/build-admin-web.sh        Flutter 构建管理端 → 拷进服务端资源目录
   ├─ 2. ./mvnw package                    jar 内含管理端产物
   └─ 3. docker build                      Dockerfile 只做「装 jar」
```

Dockerfile 应保持极简 —— **不装 Flutter SDK**（那会让构建镜像膨胀到 GB 级，
且每次构建都要重新拉 Flutter 依赖）：

```dockerfile
FROM eclipse-temurin:21-jre-alpine      # 本机已有该镜像，无需拉取
WORKDIR /app
COPY pandora_server/target/server-*.jar app.jar
EXPOSE 8080
ENTRYPOINT ["java", "-XX:MaxRAMPercentage=75", "-jar", "/app/app.jar"]
```

**⚠️ 顺序易错点**：管理端必须在 `mvn package` **之前**构建完成，
否则 jar 里会缺 `/admins` 的内容，而服务照常启动、只在访问时才 404。

### 当前部署体积（实测）

| 部分 | 体积 | 说明 |
|---|---|---|
| **jar 总计** | **84 MB** | |
| ├─ Java 依赖（`BOOT-INF/lib`） | 59.4 MB | Spring Boot 全家桶，压缩前 |
| ├─ `static/admins/canvaskit/` | 36.2 MB | **运行时只加载 5.3 MB**（见下） |
| ├─ `static/admins/assets/` | 18.5 MB | 主要是 17 MB 的中文字体 |
| └─ `static/admins/` 其余 | 2.3 MB | |

**两处可观的优化空间：**

1. **未使用的渲染器变体**。产物含 6 个 CanvasKit/skwasm 变体，
   实测运行时只请求 `canvaskit/chromium/canvaskit.wasm`（5.3 MB）。
   其余约 30 MB 是死重。**前提**：需确认用户浏览器环境可控
   （若有人用 Firefox/Safari，可能需要 full 变体，不能盲删）。
2. **字体子集化**（Open Question 7）：17 MB → 数百 KB 量级。

两者叠加可把镜像从 84 MB 降到 40 MB 上下。**都不是阻塞项**，
但在第一次交付前值得处理。

### Jenkins 流水线的隐含依赖

契约校验（tasks 7.9 / 7.10）需要启动服务端，而服务端需要 MySQL。
因此 Jenkins 上跑契约校验**必须提供 MySQL**——要么用 service 容器，
要么指定一个专用测试库。

这会让「每次构建都跑契约校验」变得不便宜。可选做法：
只在 `main` 分支或打 tag 时跑契约校验，日常构建只做编译与单元测试。

## Migration Plan

仓库尚无任何 commit，**不存在对既有代码的迁移**。执行顺序即迁移方案：

1. **首次 commit 之前**完成结构调整：`pandora_management/` → `pandora_server/`，删除空的 `backend/`、`frontend/`，新增根 `.gitignore`
2. 建立 Flutter 双入口骨架与 `core/`
3. 建立 Spring Boot 骨架与 MySQL 接入
4. 打通契约生成链路（此时端点可仅有健康检查）
5. 首次 commit —— 包含以上全部

**回滚**：无需回滚机制。0 commit 意味着任何一步都可以直接删目录重来。

## Open Questions

| # | 问题 | 影响 | 状态 |
|---|---|---|---|
| 1 | ~~Flutter 状态管理选型~~ | `core/` 与全部后续功能代码的写法 | **已定：Riverpod**。骨架阶段尚无状态可管，故未安装依赖；写第一个真实页面时引入 |
| 2 | ~~Java 基础包名与 groupId~~ | 包名铺开后的改名成本 | **已定：`com.pandora` / `com.pandora.server`**。若日后需挂公司域名，此刻改名成本仍低 |
| 3 | **认证方案**：员工端与管理端是否共用同一套 token？员工端离线场景如何续期？ | 影响服务端 filter chain 与两端存储策略 | **待定**，不阻塞骨架，但骨架已预留位置 |
| 4 | ~~MySQL 版本与部署形态~~ | 连接串、时区、字符集 | **已定：容器化 MySQL 8.4**，`utf8mb4` / `utf8mb4_unicode_ci`。⚠️ 见下方「环境阻塞」 |
| 5 | ~~CI 平台~~ | 契约校验与产物拷贝的落地方式 | **已定：Jenkins**（2026-09-12）。流水线尚未编写 —— 见下方「部署与 CI」 |
| 9 | **容器化方案** | 部署单元的数量与镜像构建方式 | **已定：单容器**。管理端 Web 产物构建期打进 jar，与后端同镜像。理由见「部署与 CI」 |
| 6 | 员工端 Android 分发方式（APK 直发 / MDM / 应用市场） | 签名与版本策略 | 待定，不阻塞骨架 |
| 7 | **中文字体是否子集化**（17MB 全量 vs 子集化至数百 KB） | 首屏体积，最大的一处优化；子集化有字形遗漏风险 | 待定 |
| 8 | **管理端应用内搜索的设计**（因 Ctrl+F 不可用而必须自建） | 管理端功能范围与交互设计 | 待定 |

### 实施中发现的额外事实

| 发现 | 影响 |
|---|---|
| **Spring Boot 4.1.1**（不是预期的 3.x） | starter 已模块化：`spring-boot-starter-webmvc`（非 `-web`）、`spring-boot-starter-flyway`、各 starter 各有配套 `-test`。`@WebMvcTest` 迁至 `org.springframework.boot.webmvc.test.autoconfigure`，但 `MockMvc` 仍在 `org.springframework.test.web.servlet` |
| **springdoc 需用 3.x 线** | 2.x 线对应 Boot 3；本机使用 3.1.1 |
| **Docker Hub 不可达** | `registry-1.docker.io:443` 超时。本机已有华为云镜像源的镜像，表明此前已用该代理绕行 |
| **Windows 开发者模式未开启** | 构建带原生插件的 Flutter 工程需要符号链接支持，否则报 `Building with plugins requires symlink support` |
| **Flutter 与 Maven 均不在 PATH** | Flutter 在 `E:\flutter`，Maven 缺失（已由 Maven Wrapper 解决）。脚本均支持 `FLUTTER_BIN` 环境变量覆盖 |

### 环境阻塞（需人工处置）

第 6 组的运行时验证（连接池、Flyway 迁移、`ddl-auto: validate`、健康检查端点）
**未完成** —— 需要可用的 MySQL 实例，而：

1. 本机未安装 MySQL 服务端（`C:\ProgramData\MySQL` 下只有 Configurator）
2. Docker Hub 不可达，镜像需经国内代理拉取
3. 已发起经华为云镜像源的拉取，尚未完成

这属于**环境准备**问题，不是代码问题。相关代码与配置已全部就位并通过编译与单元测试。
**待 MySQL 可用后，应按 tasks.md 第 6 组的 6.5–6.8 逐条验证。**
