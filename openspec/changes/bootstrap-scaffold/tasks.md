> 状态截至 2026-09-12。
> 第 1、3、4、5 组已完成并验证；第 6 组的运行时验证被**环境**阻塞（无可用 MySQL），
> 详见 `design.md` 的「环境阻塞」一节。第 7、8 组的代码与脚本已就位，运行时验证同样待 MySQL。

## 1. 仓库结构调整（零成本窗口，最先做）✅

- [x] 1.1 将 `pandora_management/` 重命名为 `pandora_server/`
- [x] 1.2 删除 `pandora_server/backend/` 与 `pandora_server/frontend/` 两个空目录
- [x] 1.3 在仓库根新建 `.gitignore`，覆盖 Dart、Java、Node 三套工具链构建产物
- [x] 1.4 在根 `.gitignore` 中追加 IDE 与系统文件规则
- [x] 1.5 在根 `.gitignore` 中追加管理端 Web 产物目录
- [x] 1.6 验证：5 条规则逐条 `git check-ignore` 验证命中

## 2. 前置决策确认 ✅

- [x] 2.1 Java 基础包名与 groupId → **`com.pandora` / `com.pandora.server`**
- [x] 2.2 CI 平台 → **暂缓**（仓库尚无远端）
- [x] 2.3 MySQL 版本与形态 → **容器化 MySQL 8.4**，`utf8mb4` / `utf8mb4_unicode_ci`
- [x] 2.4 Flutter 状态管理选型 → **Riverpod**（骨架期无状态可管，未安装依赖）
- [x] 2.5 决策结果已回填 `design.md`

## 3. Flutter Web 管理后台技术验证（spike）✅

- [x] 3.1 2000 行 × 8 列验证页面（列筛选、排序、行内编辑、横向滚动、SelectionArea）
- [x] 3.2 实测首屏加载与内存
- [x] 3.3 实测 Ctrl+F —— **不可用**，DOM 判定性证据
- [ ] 3.4 文本选中/复制/右键/自动填充逐项实测 —— **仅完成原理性判定**，未逐项实测
- [x] 3.5 深层路由直接访问与刷新 —— **通过**
- [ ] 3.6 连续使用一整个工作日 —— **需人工执行**
- [x] 3.7 汇总结论：**Flutter Web 可胜任**，未推翻 D1/D2
- [x] 3.8 结论写入 `design.md`，临时验证页面已移除
- [x] 3.9 **【严重】** CanvasKit 默认走 Google CDN → `--no-web-resources-cdn`
- [x] 3.10 **【严重】** 中文默认豆腐块 → 内嵌 `NotoSansSC-VF.ttf`

## 4. Flutter 双入口骨架 ✅

- [x] 4.1 `lib/` 下建立 `core/`、`field/`、`admin/`
- [x] 4.2 `go_router` 18.0.1，路由基础设施在 `core/router/`
- [x] 4.3 引入 `dio`、`flutter_secure_storage`
- [x] 4.4 `core/theme/` 共用主题，统一 `fontFamily: 'NotoSansSC'`
- [x] 4.5 `lib/main_field.dart` 入口与占位首页
- [x] 4.6 `lib/main_admin.dart` 入口与占位首页
- [x] 4.7 验证：`flutter analyze` 零问题；6 个测试全过（含两端的字体一致性断言）
- [x] 4.8 验证：管理端二级路由 `/system` 可直达（测试覆盖）
- [x] 4.9 移除默认计数器 Demo 及其测试
- [x] 4.10 `README.md` 说明双入口、构建命令，并**明确管理端 UI 也在本工程内**
- [x] 4.11 构建命令均含 `--no-web-resources-cdn`（README、入口文件注释、部署脚本三处）
- [ ] 4.12 验证员工端 APK 同样内嵌字体 —— **待构建 Android 产物后确认**
- [ ] 4.13 决定中文字体是否子集化 —— **待定**（design.md Open Question 7）

## 5. 服务端骨架（Spring Boot）✅

- [x] 5.1 创建 Spring Boot 工程（**Spring Boot 4.1.1**，非预期的 3.x）
- [x] 5.2 `pom.xml` 配置非标准源码布局 + 排除 `tests` 包避免重复编译
- [x] 5.3 五个平级目录建立完毕（各含 `package-info.java` 说明职责）
- [x] 5.4 验证：`./mvnw compile` 与 `./mvnw test` 均通过，源码定位与测试发现正常
- [x] 5.5 README 记录 IDEA 源码根标记步骤
- [x] 5.6 统一响应体 `ApiResponse`（成功失败同构，`fields` 永不为 null）
- [x] 5.7 全局异常处理：记录完整堆栈，响应体不含堆栈/类名/内部信息
- [x] 5.8 参数校验失败统一处理，响应指明具体字段
- [x] 5.9 健康检查：actuator，`show-details: always`
- [x] 5.10 分环境配置，敏感值走环境变量（prod 无默认值）
- [ ] 5.11 验证：以不同 profile 启动 —— **待 MySQL**
- [x] 5.12 验证：8 个测试全过，含「响应体不泄露内部信息」与「中文 UTF-8 编码正确」

## 6. MySQL 接入 🟡 代码就位，运行时验证待环境

- [x] 6.1 依赖：Spring Data JPA、MySQL 驱动、Flyway、HikariCP
- [x] 6.2 按环境配置数据源，凭据走环境变量
- [x] 6.3 `ddl-auto: validate`（明确不用 update/create）
- [x] 6.4 Flyway 基线迁移脚本 `V1__baseline.sql`
- [ ] 6.5 验证：连接池建立且不改表 —— **待 MySQL**
- [ ] 6.6 验证：`validate` 检出实体与表结构不一致 —— **待 MySQL**
- [ ] 6.7 验证：空库上迁移脚本按序执行 —— **待 MySQL**
- [ ] 6.8 验证：数据库不可达时启动失败并给出可定位信息 —— **待 MySQL**
- [x] 6.9 `schema/` 只放数据形状定义（含 `package-info` 约束说明）

## 7. OpenAPI 契约链路 🟡 链路已搭，待契约产出

- [x] 7.1 springdoc-openapi **3.1.1**（3.x 线对应 Boot 4），已配置
- [x] 7.2 契约导出脚本 `pandora_server/scripts/export-openapi.sh`
- [x] 7.3 Dart 生成器 `swagger_dart_code_generator` 4.1.1 + `build_runner`，已解析
- [x] 7.4 `build.yaml` 生成配置 + `scripts/generate-clients.sh`
- [ ] 7.5 验证：生成的客户端可被两个入口引用并编译 —— **待契约产出**
- [ ] 7.6 验证：删除后重新生成得到等价结果 —— **待契约产出**
- [ ] 7.7 CI 契约校验 —— **待 CI 平台确定**
- [ ] 7.8 CI 客户端生成校验 —— **待 CI 平台确定**
- [ ] 7.9 CI 失败信息可区分契约问题与生成器问题 —— **待 CI 平台确定**

## 8. 管理端 Web 托管 🟡 配置与产物就位，运行时验证待环境

- [x] 8.1 构建流程 `scripts/build-admin-web.sh`，`--base-href=/admins/` 并注明成对修改
- [x] 8.2 产物拷贝至 `static/admins/` 的步骤（脚本内校验 + 失败即中断）
- [x] 8.3 SPA 深链回退：`AdminWebConfig` 自定义 `PathResourceResolver`
- [x] 8.4 回退规则不吞真实静态资源（先判存在再回退）
- [x] 8.5 服务端配置注释指向客户端 `--base-href`（两处互相指认）
- [ ] 8.6 验证：`/admins` 正常加载 —— **待服务端可启动**
- [ ] 8.7 验证：深链直达与刷新不 404 —— **待服务端可启动**
- [ ] 8.8 验证：全部资源请求以 `/admins/` 开头且无 404 —— **待服务端可启动**
- [x] 8.9 验证：产物目录已被 `.gitignore` 忽略（`git check-ignore` 命中）
- [x] 8.10 构建脚本内含产物校验：`useLocalCanvasKit:true` 与内嵌字体，缺任一即失败

## 9. 收尾与验收

- [ ] 9.1 通读六个 capability 的 spec，逐条确认验收场景可执行
- [x] 9.2 `openspec validate bootstrap-scaffold` 通过
- [x] 9.3 根目录结构与 `repo-layout` spec 一致
- [x] 9.4 全仓库检索不到明文口令或密钥
- [ ] 9.5 建议：评估 Flutter 从 `master` 切至 stable 或 beta
- [ ] 9.6 首次 commit
