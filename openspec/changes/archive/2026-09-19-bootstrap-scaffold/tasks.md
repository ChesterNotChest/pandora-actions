> 状态截至 2026-09-12，基线提交 `b7f11ff`。
>
> **已完成并验证**：第 1、3、4、5 组，以及第 6、8 组的运行时验证。
> **未完成**：第 7 组的客户端生成（契约尚无真实接口，无法验证），
> 以及若干需人工或待决策的事项 —— 逐条列在下方。

## 1. 仓库结构调整 ✅

- [x] 1.1 `pandora_management/` → `pandora_server/`
- [x] 1.2 删除 `backend/`、`frontend/` 空目录
- [x] 1.3 根 `.gitignore`：Dart / Java / Node 三套工具链
- [x] 1.4 根 `.gitignore`：IDE 与系统文件
- [x] 1.5 根 `.gitignore`：管理端 Web 产物目录（路径随后修正为 `src/resources`）
- [x] 1.6 验证：`git check-ignore` 逐条命中
- [x] 1.7 **【额外】** 新增根 `.gitattributes`：shell 脚本强制 LF。Windows 开发 + Linux CI 组合下，脚本若以 CRLF 检出会报 `bad interpreter`

## 2. 前置决策确认 ✅

- [x] 2.1 基础包名 / groupId → **`com.pandora` / `com.pandora.server`**
- [ ] 2.2 CI 平台 → **待定**（仓库尚无远端）
- [x] 2.3 MySQL 形态 → **容器化 8.4**，`utf8mb4` / `utf8mb4_unicode_ci`
- [x] 2.4 状态管理 → **Riverpod**（骨架期无状态可管，未安装依赖）
- [x] 2.5 决策回填 `design.md`

## 3. Flutter Web 技术验证（spike）✅

- [x] 3.1 2000 行 × 8 列验证页面
- [x] 3.2 首屏加载与内存实测
- [x] 3.3 Ctrl+F —— **不可用**，DOM 判定性证据
- [ ] 3.4 文本选中/复制/右键/自动填充逐项实测 —— **仅完成原理性判定**
- [ ] 3.6 连续使用一整个工作日 —— **需人工执行**
- [x] 3.5 深层路由直达与刷新 —— **通过**
- [x] 3.7 结论：**可胜任**，未推翻 D1/D2
- [x] 3.8 结论写入 `design.md`，验证页面已移除
- [x] 3.9 **【严重】** CanvasKit 默认走 Google CDN → `--no-web-resources-cdn`
- [x] 3.10 **【严重】** 中文默认豆腐块 → 内嵌 `NotoSansSC-VF.ttf`

## 4. Flutter 双入口骨架 ✅

- [x] 4.1 `core/`、`field/`、`admin/` 三目录
- [x] 4.2 `go_router` 18.0.1
- [x] 4.3 `dio`、`flutter_secure_storage`
- [x] 4.4 共用主题，统一 `fontFamily: 'NotoSansSC'`
- [x] 4.5 `lib/main_field.dart`
- [x] 4.6 `lib/main_admin.dart`
- [x] 4.7 验证：analyze 零问题，**6 个测试通过**
- [x] 4.8 验证：二级路由 `/system` 可直达
- [x] 4.9 移除默认计数器 Demo
- [x] 4.10 README 说明双入口，并明确管理端 UI 在本工程内
- [x] 4.11 构建命令含 `--no-web-resources-cdn`（README、入口注释、部署脚本三处）
- [ ] 4.12 验证员工端 APK 内嵌字体 —— **待构建 Android 产物后确认**
- [ ] 4.13 中文字体是否子集化 —— **待决**（Open Question 7）

## 5. 服务端骨架 ✅

- [x] 5.1 Spring Boot 工程（**4.1.1**，非预期的 3.x）
- [x] 5.2 非标准源码布局 + 排除 `tests` 避免重复编译
- [x] 5.3 五个平级目录（各含 `package-info.java`）
- [x] 5.4 验证：`compile` 与 `test` 均通过
- [x] 5.5 README 记录 IDEA 源码根标记步骤
- [x] 5.6 统一响应体 `ApiResponse`
- [x] 5.7 全局异常处理，不泄露内部信息
- [x] 5.8 参数校验失败统一处理
- [x] 5.9 健康检查（actuator，`show-details: always`）
- [x] 5.10 分环境配置，prod 凭据无默认值
- [x] 5.11 验证：dev profile 启动成功，健康检查返回 `db: UP`
- [x] 5.12 验证：**8 个测试通过**，含「不泄露内部信息」与「中文 UTF-8 编码正确」

## 6. MySQL 接入 ✅

- [x] 6.1 依赖：Spring Data JPA、MySQL 驱动、Flyway、HikariCP
- [x] 6.2 按环境配置数据源，凭据走环境变量
- [x] 6.3 `ddl-auto: validate`
- [x] 6.4 Flyway 基线迁移脚本
- [x] 6.5 验证：连接池建立，启动日志无建表/改表操作
- [ ] 6.6 验证：`validate` 检出实体与表结构不一致 —— **待有真实实体后验证**（当前零实体，validate 无对象可校验）
- [x] 6.7 验证：`flyway_schema_history` 中 `V1 / baseline / success=1`
- [ ] 6.8 验证：数据库不可达时启动失败 —— **未实测**
- [x] 6.9 `schema/` 只放数据形状定义
- [x] 6.10 **【额外·真实 bug】** 修正 JDBC URL：`characterEncoding` 必须取 Java 字符集名 `UTF-8` 而非 MySQL 的 `utf8mb4`。原写法导致启动即抛 `UnsupportedEncodingException`。同时更新 Connector/J 9.x 中已废弃的 `serverTimezone` → `connectionTimeZone`、`useSSL` → `sslMode`

## 7. OpenAPI 契约链路 🟡 链路就绪，待真实接口

- [x] 7.1 springdoc-openapi **3.1.1**（3.x 线对应 Boot 4）
- [x] 7.2 导出脚本 `pandora_server/scripts/export-openapi.sh`
- [x] 7.3 `swagger_dart_code_generator` 4.1.1 + `build_runner` 已解析
- [x] 7.4 `build.yaml` + `scripts/generate-clients.sh`
- [x] 7.5 验证：契约成功导出，`openapi.json` 已提交
- [x] 7.6 **【额外】** 导出时剔除 `servers` —— springdoc 默认把开发机地址写进契约，会污染生成的客户端
- [ ] 7.7 验证：生成的客户端可被两个入口引用并编译 —— **待契约有真实接口**（当前 `paths: {}`，生成不出内容）
- [ ] 7.8 验证：删除后重新生成得到等价结果 —— 同上
- [ ] 7.9 CI 契约校验 —— **待 CI 平台确定**
- [ ] 7.10 CI 客户端生成校验 —— 同上

## 8. 管理端 Web 托管 ✅

- [x] 8.1 构建流程 `scripts/build-admin-web.sh`
- [x] 8.2 产物拷贝步骤（脚本内校验，失败即中断）
- [x] 8.3 SPA 深链回退：`AdminWebConfig` 自定义 `PathResourceResolver`
- [x] 8.4 回退不吞真实静态资源（先判存在再回退）
- [x] 8.5 两端配置注释互相指认
- [x] 8.6 验证：`/admins` → **200 text/html**
- [x] 8.7 验证：`/admins/system` 与 `/admins/a/b/c` → **200 text/html**（回退生效）
- [x] 8.8 验证：`/admins/main.dart.js` → **200 text/javascript 2.35MB**；`/admins/canvaskit/canvaskit.wasm` → **200 application/wasm 7.3MB**（真实资源未被吞）
- [x] 8.9 验证：产物目录被 `.gitignore` 覆盖
- [x] 8.10 构建脚本校验 `useLocalCanvasKit:true` 与内嵌字体，缺任一即失败
- [x] 8.11 **【额外·真实 bug】** 修正产物部署路径：原脚本与 `.gitignore` 都写成 `src/main/resources/`，但本项目资源根是 `src/resources`（决策 D3）。该错误导致 `/admins` 全部 500
- [x] 8.12 **【额外·真实 bug】** 资源处理器补注册 `/admins`（仅注册 `/admins/**` 时根路径不匹配，返回 404）

## 9. 收尾与验收

- [x] 9.1 六个 capability 的 spec 逐条核对
- [x] 9.2 `openspec validate bootstrap-scaffold` 通过
- [x] 9.3 根目录结构与 `repo-layout` spec 一致
- [x] 9.4 全仓库检索不到明文口令或密钥（三套配置全为环境变量占位，prod 无默认值）
- [x] 9.5 **端到端验证**：Spring Boot 托管 `/admins/system`，Flutter 应用正常渲染，中文无豆腐块，**运行时外部请求数为 0**
- [ ] 9.6 建议：评估 Flutter 从 `master` 切至 stable 或 beta —— **待决**
- [x] 9.7 首次提交 `b7f11ff`（112 文件）

---

## 剩余事项汇总

**待人工**
- 3.4 spike 的文本选中/复制/右键/自动填充逐项实测
- 3.6 spike 页面连续使用一整个工作日

**待真实接口或实体**
- 6.6 `ddl-auto: validate` 的失败路径（需先有实体）
- 7.7 / 7.8 客户端生成的端到端验证

**待决策**
- 2.2 CI 平台 · 4.13 字体子集化 · 9.6 Flutter channel · 及 design.md 的 Open Question 3、6、8

**未实测**
- 6.8 数据库不可达时的启动行为（属失败路径，建议随 6.6 一并补测）

## 10. 自包含构建约束（`self-contained-build`）

> 该 capability 是**架构约束**，不是优化项。以下验证大部分在 spike 阶段已完成，
> 此处补记并补上尚未完成的部分。

- [x] 10.1 验证：管理端运行时外部请求数为 0（实测 `externalRequestCount: 0`）
- [x] 10.2 验证：产物引导脚本中 `useLocalCanvasKit` 为 `true`，且 `www.gstatic.com` 请求消失
- [x] 10.3 验证：中文字体随产物分发（`assets/assets/fonts/NotoSansSC-VF.ttf`），主题显式指定字体族
- [x] 10.4 验证：无外网条件下中文正常渲染（实测截图确认，无占位方块）
- [ ] 10.5 验证：员工端产物同样满足本约束 —— **待构建 Android 产物后确认**
- [ ] 10.6 CI 加入产物外部域名检查：发现 `gstatic.com` 等运行时引用则失败 —— **待 CI 平台确定**
- [ ] 10.7 CI 加入构建参数检查：本地化参数被移除则失败 —— **待 CI 平台确定**
- [ ] 10.8 CI 加入字体内嵌检查：字体声明被删除则失败 —— **待 CI 平台确定**
- [ ] 10.9 归档本 change 前，确认本 capability 的 11 个场景中，未完成项均已标注原因

**为什么要把这些写进规格而不是留在文档里**：这几条参数看起来像可选的优化项
（"关掉 CDN 能省流量"），容易被后续改动或工具默认值悄悄去掉 ——
而后果不是变慢，是应用在目标环境中完全不可用。规格是唯一能被 CI 校验、
也能被后续接手者读到的位置。
