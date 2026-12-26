# Pandora Actions

面向内部团队的一体化协作与经营管理平台：员工使用 Flutter 移动端，管理员使用 Web 管理后台，服务端为 Java + Spring Boot + MySQL，统一承载业务 API 与管理端静态页面。

本文件是课程验收与新成员的项目入口。实际行为以仓库源码、配置和 OpenSpec 主规格为准。

## 项目功能

- **任务与目标**：任务创建、动态审核、验收完成、负责人交接与离职顺延、任务历史版本与管理员恢复；目标管理、公司展示配置与归档只读查询。
- **日志与 AI 分析**：按人按业务日期保存日志原文，支持补写与有限编辑；保存后异步生成个人画像、近期建议和职业规划建议。
- **客户管理**：企业/个人客户资料、创始人全量维护、普通人员按显式授权逐字段查看、对接记录审核、任务关联客户；管理员在 Web 端进行 Excel 导入预览与原子提交。
- **组织与人事**：部门、团队、人员归属与负责人任命；管理员办理入职/离职/复职、重置密码；劳动合同、PDF 附件、页图字段识别与到期提醒。
- **协作与通知**：任务/日志评论、共享标签、任务置顶与个人十大任务、每日事项、通知中心、EMAS 系统推送、ETag/304 条件读取、节假日与调休标记。
- **安全与审计**：统一认证会话、按「职位 × 资源 × 操作」权限矩阵判定组织范围与资源权限、操作审计、登录失败频控、合同/头像文件访问控制。
- **开放契约**：OpenAPI 由服务端控制器派生并提交版本库，两端共用生成的 Dart 客户端，契约漂移由持续集成检查。

## 三个核心业务流程

### 1. 任务协同、审核与验收

任务创建时所属部门固定，当前负责人初始化为创建者。任务状态为 **待审核、已驳回、进行中、待验收、已完成**：审核人根据当前负责人和有效组织树动态解析，具备审核资格的操作者恰好是审核人时按自审通过处理；当前负责人可维护内容、关联人、标签并申请验收，验收通过后进入已完成，已完成是生命周期终点。负责人变更须走交接申请与审核；负责人离职/失效时按部门负责人、创始人的顺序自动顺延，并触发通知收件关系刷新。全过程可查询任务历史版本，管理员可按规则恢复到旧版本。

### 2. 日志与 AI 分析

日志以「创建人 + 业务日期」唯一：当天可新建，前两天缺失时可补写；任何日志仅在创建后 24 小时内可修改原文、任务引用与标签，历史日志只读。日志原文、引用和初始标签在同一事务保存，原文提交成功后才投递后台 AI 生成任务，HTTP 不等待外部模型。报告固定包含 `portrait`、`recentAdvice`、`careerAdvice` 三个字段，只基于该用户已保存的日志原文和个人上下文生成；生成失败不回滚原文、不用旧报告冒充结果，当天最近一次真实失败可在服务端允许时重试，不提供降级或模拟数据开关。

### 3. 客户资料、授权与对接

创始人对客户资料全量读写；其他在职人员仅通过 `customer_user` 显式关联查看本人客户，六项字段权限决定联系方式、地址、备注、会员权益、活动参与次数、未中奖次数是否返回，服务端在响应前裁剪，并支持收回时刻。有客户查看权的人员可提交对接记录：员工记录进入待审核，仅作者与创始人可见；创始人审核后通过或驳回，创始人本人新增免审查。任务可关联客户，查看与写入均需同时满足任务与客户两侧当前权限。管理员可通过 Web 端 Excel 导入预览与提交客户，该入口不扩大一般客户权限。

## 架构与目录

- 服务端为**单一部署单元**：jar 同时提供 `/api/**` 业务接口与 `/admins/**` 管理端 Web 产物；浏览器与管理端 API 同源，不配置 CORS。
- 员工端为独立 Flutter 原生应用（主要发布形态为 Android APK），与管理端 Web 共享 `lib/core/` 和同一份生成的 API 客户端，但两端入口、路由与代码产物隔离。
- 数据库表结构只由 Flyway 迁移演进，JPA `ddl-auto: validate` 只校验不改表；本地开发启动时自动执行迁移。
- 所有持久化绝对时刻与 API 响应使用 UTC，日期保持 `YYYY-MM-DD`；业务日/自然月由固定偏移 `BUSINESS_ZONE` 决定（默认 `+08:00`），客户端 `PANDORA_TIME_ZONE` 必须与之一致。

```text
.
├── pandora_server/                 # Java 服务端（非标准 Maven 布局）
│   ├── src/com/pandora/server/     # controller/services/repositories/schema/requests/tests
│   ├── src/db/migration/           # Flyway Java 迁移（V49、V52）
│   ├── src/resources/              # application*.yml、SQL 迁移 db/migration
│   ├── openapi.json                # 服务端导出的 OpenAPI 契约
│   ├── scripts/                    # export-openapi.sh、旧归属迁移预检
│   └── pom.xml / mvnw / mvnw.cmd
├── pandora_actions/                # Flutter 工程：员工端 + 管理端
│   ├── lib/main_field.dart         # 员工端入口
│   ├── lib/main_admin.dart         # 管理端入口
│   ├── lib/core/                   # 共享会话、登录、运行时、主题、API 适配与生成客户端
│   ├── lib/field/                  # 员工端页面与业务适配
│   ├── lib/admin/                  # 管理端页面与业务适配
│   ├── openapi/openapi.json        # 客户端使用的契约副本
│   ├── tool/                       # 入口隔离、Web 产物与浏览器验收工具
│   └── test/
├── openspec/                       # 主规格、测试计划、变更与归档
├── security/                       # 安全测试运行器、SQL 审查清单与脱敏报告
├── performance/                    # JMeter 计划、脚本、证据与性能报告
├── scripts/                        # 管理端 Web、APK、契约生成与 CI 检查入口
├── deploy/                         # 部署、迁移与证书/密钥辅助脚本
├── ci/                             # Jenkins 镜像定义
├── Dockerfile / Jenkinsfile / .github/workflows/
```

接口约定：统一响应体为 `{success, data, error}`；成功与失败同构，失败不返回堆栈或内部路径。常用入口：

- 健康检查：`GET /actuator/health`（开启详细依赖状态）
- OpenAPI JSON：`GET /v3/api-docs`；Swagger UI：`GET /swagger-ui.html`
- 管理端 Web：`/admins/`

## 技术栈与依赖版本

| 组件 | 版本 / 说明 |
|---|---|
| 服务端 | Java 17、Spring Boot `4.1.1`、Maven Wrapper `3.3.4`（Maven `3.9.16`） |
| 数据与迁移 | MySQL `8.4`、Spring Data JPA、Flyway（含 MySQL 模块） |
| 服务端主要库 | springdoc-openapi `3.1.1`、PDFBox `3.0.3`、阿里云 OSS SDK `3.18.5`、credentials-java `1.0.8`、tea `1.4.3`、EMAS Push `2.1.10` |
| 员工端 / 管理端 | Flutter `3.47.5` stable、Dart SDK `^3.13.0`（CI 为 Dart `3.13.4`）、应用版本 `1.0.2+16` |
| 客户端主要库 | `go_router ^18.0.1`、`dio ^5.11.1`、`chopper ^8.7.1`、`flutter_secure_storage ^11.1.1`、`image_picker ^1.2.4`、`build_runner ^2.16.1`、Android Gradle `9.3.1` |
| 运行镜像 | `eclipse-temurin:21-jre-noble`（仅运行预构建 jar，不包含 JDK/Flutter 构建工具） |
| 脚本与检查 | Python `3.10+`（CI 为 `3.12`）、Node `22` + OpenSpec `1.14.1`（仅规格校验需要）；性能资产使用 Apache JMeter `5.6.3` |
| Python 依赖 | `fonttools[woff]==4.59.2`、`brotli==1.2.1`、`PyMySQL[rsa]==1.1.2`（后端测试/迁移预检） |

Windows 本机执行 `.sh` 脚本时使用 Git Bash；Android 构建需要 Android SDK，若 `flutter pub get` 提示插件符号链接错误，请在客户端 README 的「开发环境前置」中处理。

## 配置示例与外部能力条件

本地配置从仓库根目录的样例文件复制：

```powershell
Copy-Item .env.example .env
```

```bash
cp .env.example .env
```

服务端以 `optional:file:./.env[.properties]` 和 `optional:file:../.env[.properties]` 读取 `.env`（从仓库根或 `pandora_server/` 启动均可命中）。`.env` 不入库；也可直接通过操作系统环境变量注入。**以下尖括号均为占位值，不要提交真实凭据。**

```dotenv
# 数据库与时区
DB_HOST=127.0.0.1
DB_PORT=3306
DB_NAME=pandora
DB_USER=pandora
DB_PASSWORD=<数据库口令>
BUSINESS_ZONE=+08:00
SERVER_PORT=8080

# OSS：dev/prod 启动即校验必填项（无本地目录回退）
OSS_BUCKET=<bucket>
OSS_REGION=cn-hangzhou
OSS_KEY_PREFIX=<environment-prefix>
OSS_CREDENTIALS_MODE=sts
OSS_ACCESS_KEY_ID=<临时 AccessKeyId>
OSS_ACCESS_KEY_SECRET=<临时 AccessKeySecret>
OSS_SECURITY_TOKEN=<临时 SecurityToken>

# 劳动合同 PDF 上传签名密钥：不配置不影响启动，但上传会失败；配置后至少 32 字节
# EMPLOYEE_CONTRACT_UPLOAD_SIGNING_KEY=<至少32字节随机串>

# AI 报告（OpenAI 兼容端点；未配置时非 AI 功能可启动）
AI_BASE_URL=https://<workspace>.<region>.maas.aliyuncs.com/compatible-mode/v1
AI_API_KEY=<模型密钥>
AI_MODEL=<模型名>
AI_MAX_TOKENS=32000
AI_RESPONSE_FORMAT=json_object

# 以下均为可选项
# SSL_ENABLED=false
# EMAS_PUSH_ENABLED=false
# SMTP_HOST= / SMTP_FROM= / TEXTBELT_API_KEY=
```

完整键名与默认值见 [.env.example](.env.example)、[application.yml](pandora_server/src/resources/application.yml) 与各 profile 配置；源码还支持 `HOLIDAY_*`、`AVATAR_CLEANUP_*`、`AI_ATTEMPT_TIMEOUT_SECONDS`、`EMPLOYEE_CONTRACT_UPLOAD_RECEIPT_TTL` 等可调项。

| 外部能力 | 必须条件与未配置行为 |
|---|---|
| MySQL 8.4 | 必需。先建空库，本地启动由 Flyway 自动迁移；库不存在、连接失败或结构与实体不一致都会导致启动失败。 |
| OSS 对象存储 | dev/prod 启动必需，没有本地目录回退。使用 `OSS_CREDENTIALS_MODE=sts` 时必须同时提供三项临时凭据且不得配置 `OSS_ROLE_NAME`；使用 `ecs_ram_role` 时依赖 ECS 实例 RAM 角色且不得配置静态 STS 凭据。缺项或格式非法启动失败。仅验证启动可填非空占位值，但头像、劳动合同附件等真实文件能力必须配置可访问的 Bucket 与有效凭据。 |
| AI 分析 | 非启动必需。`AI_BASE_URL`、`AI_API_KEY`、`AI_MODEL` 任一缺失时非 AI 功能仍可运行，健康检查中 AI 组件为 `DEGRADED`，报告生成按 `AI_UPSTREAM_FAILED` 失败。没有关闭 AI、模拟或降级开关；运行中不因失败改换模型或响应格式。`AI_RESPONSE_FORMAT` 可为 `json_object` / `json_schema` / `none`；推理模型建议按需提高 `AI_MAX_TOKENS`（应用默认 8192）。 |
| 劳动合同签名与附件 | `EMPLOYEE_CONTRACT_UPLOAD_SIGNING_KEY` 可选但非空时至少 32 字节；未配置时启动正常但合同上传明确失败。附件读写依赖 OSS。 |
| EMAS 移动推送 | 默认 `EMAS_PUSH_ENABLED=false`，装配 Noop 端口，不请求凭证或推送；应用内通知仍可用。开启时需配置 AppKey、模板等，且服务端只接受 ECS 实例 RAM 角色凭证（需能访问 ECS 元数据服务），不接受长期 AccessKey 配置；客户端厂商推送参数通过 Android 本地配置/Gradle 属性/环境变量注入。推送为 best-effort。 |
| SMTP / Textbelt 短信 | 可选公共消息能力。主机或发件人为空、短信 key 为空时对应发送返回 `UNCONFIGURED`，不影响启动。 |
| 节假日远程数据 | dev/test 默认关闭远程抓取并读取内置快照；prod 默认开启后台抓取，部署网络需允许访问配置中的两个节假日来源域名。 |
| TLS 与证书 | 非生产默认关闭（本地 HTTP）；prod 必须显式启用 TLS 并提供证书路径、口令与类型，缺失会拒绝启动。自签证书需在客户端构建时按需注入主机与证书 DER SHA-256 指纹；Web 端由浏览器处理证书信任。 |
| 客户端构建参数 | 原生端必须提供 `PANDORA_API_BASE_URL`（绝对 http(s) 地址），否则登录和业务页面显式不可用；`PANDORA_TIME_ZONE` 默认 `+08:00`，须与后端 `BUSINESS_ZONE` 一致；自签 HTTPS 追加 `PANDORA_TLS_PIN_HOST`、`PANDORA_TLS_PIN_SHA256`。Web 管理端同源部署时自动使用当前页面 Origin。 |

## 从空库初始化到运行

以下为当前支持的本地路径：本机（或容器）MySQL + Maven Wrapper 启动服务端 + 服务端托管管理端 Web + Flutter 运行/构建员工端。

### 1. 准备工具与空数据库

需要 JDK 17、MySQL 8.4、Flutter 3.47.5（含 Dart 3.13.x）、Python 3.10+；执行管理端 Web 构建还需安装字体脚本依赖。

创建空库与账号（库必须使用 `utf8mb4`）：

```sql
CREATE DATABASE pandora CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER 'pandora'@'%' IDENTIFIED BY '<数据库口令>';
GRANT ALL PRIVILEGES ON pandora.* TO 'pandora'@'%';
```

也可用本地容器启动等价实例：

```bash
docker run --name pandora-local-mysql -d \
  -e MYSQL_DATABASE=pandora -e MYSQL_USER=pandora \
  -e MYSQL_PASSWORD='<数据库口令>' -e MYSQL_ROOT_PASSWORD='<root口令>' \
  -p 127.0.0.1:3306:3306 mysql:8.4
```

不需要手工建表：空库由 Flyway 在服务启动时迁移到最新结构。

### 2. 配置环境

按上一节示例在仓库根创建 `.env`，至少填好数据库与 OSS 配置。若只验证启动和文字接口，OSS 可先填格式合法的占位值；涉及头像、合同附件时替换为真实可用的 OSS/STS 配置。AI、推送、邮件/短信可稍后配置。

### 3. 构建管理端 Web（同源托管所需）

管理端完整本地联调使用服务端托管的 Web 产物。先安装字体处理依赖并构建：

```bash
python -m pip install -r scripts/web-font-requirements.txt
python scripts/ci/run_checks.py frontend-build
```

构建会将 release 产物写入 `pandora_server/src/resources/static/admins/`（该目录被忽略，不入库）。若跳过此步，API 仍可运行，但 `/admins/` 没有页面。

### 4. 启动服务并验证

```powershell
cd pandora_server
.\mvnw.cmd spring-boot:run
```

Git Bash / Linux / macOS：

```bash
cd pandora_server
./mvnw spring-boot:run
```

默认激活 `dev` profile，端口取 `SERVER_PORT`（默认 8080）。首次启动会依次执行 Flyway 迁移、JPA 结构校验并监听端口。验证：

```bash
curl http://127.0.0.1:8080/actuator/health
curl http://127.0.0.1:8080/v3/api-docs
```

健康检查应能返回 JSON，且数据库组件为 `UP`；若未配置 AI，AI 组件会报告 `DEGRADED` 并列出缺项，整体状态可能因此不是 `UP`，这属于预期行为。接口契约正常返回即说明服务已就绪。

> 发布与 CI 不采用本地自动迁移顺序：它们先执行独立的 `OrganizationMigrationCli baseline`，再运行旧归属预检脚本，最后执行 `OrganizationMigrationCli migrate`；空库和存量库的正式准备流程见 [scripts/ci/README.md](scripts/ci/README.md)、[deploy/deploy-dev.sh](deploy/deploy-dev.sh) 与数据访问规范。

### 5. 首次管理员注册与登录前提

管理端地址：<http://127.0.0.1:8080/admins/>。首次进入且数据库尚未完成初始化时，页面会显示管理员注册表单，需要填写登录名、姓名、密码、邮箱/手机号（选填）和**内部设置码**。内部设置码不写入本文档，请向项目维护者获取（当前实现位于服务端 `AdminSetupService`）。无页面时也可按 `/v3/api-docs` 调用 `GET/POST /api/admin/auth/setup` 完成同一流程。

初始化与登录前提：

- 系统不内置默认账号或演示密码；首次注册创建唯一的**管理员**账号，若存在旧管理员会被降为普通员工。
- 只有当前在职的**管理员**账号可以登录管理端 Web 并取得管理端会话；其他职位即使凭据正确也会被准入拒绝。
- 管理员登录后先维护部门/团队和人员，再为人员分配职位与组织归属；系统为新人员生成一次性初始密码，仅在创建/重置响应中展示一次。
- 员工端要求账号为在职启用状态，使用管理员交付的登录名和初始密码登录；密码至少 8 个字符且 UTF-8 编码不超过 72 字节。员工端与管理端会话按通道隔离，退出以服务端撤销为准，员工端访问凭据过期后用长期刷新凭据续期。

### 6. 运行员工端与管理端客户端

**员工端（Flutter）**：先安装锁文件依赖，再运行。Android 模拟器访问宿主机用 `10.0.2.2`；Windows 桌面调试可用 `127.0.0.1`；真机使用可访问的宿主机地址。

```bash
cd pandora_actions
flutter pub get --enforce-lockfile
flutter run -t lib/main_field.dart \
  --dart-define=PANDORA_API_BASE_URL=http://10.0.2.2:8080 \
  --dart-define=PANDORA_TIME_ZONE=+08:00
```

若目标 Android 系统拒绝明文 HTTP，或后端使用自签 HTTPS，请改用 HTTPS 地址并按证书固定参数构建。构建 release APK 时，将地址、时区及（自签 HTTPS 时）证书固定参数写入不入库的本机 JSON：

```json
{
  "PANDORA_API_BASE_URL": "https://<host>:<port>",
  "PANDORA_TIME_ZONE": "+08:00",
  "PANDORA_TLS_PIN_HOST": "<host>",
  "PANDORA_TLS_PIN_SHA256": "<证书DER的64位十六进制SHA-256>"
}
```

系统信任的正常证书链可省略后两项；仅当主机匹配且证书有效时才会启用自签回退。在仓库根执行：

```bash
python scripts/build-field-apk.py --dart-define-from-file=path/to/local-defines.json
```

脚本按受支持顺序执行 `flutter pub get`、插件注册表校验、release APK 构建和 APK 校验，产物移动到 `outputs/pandora-dev-<时间戳>.apk` 并打印 SHA-256。当前 release APK 使用调试签名，正式分发前需由项目方替换签名配置；Windows 遇到插件符号链接错误时按 [客户端 README](pandora_actions/README.md) 处理。

**管理端 Web**：管理端完整路径为服务端同源托管，完成步骤 3、4 后访问 `/admins/` 并用管理员账号登录即可。`flutter run -t lib/main_admin.dart` 只用于界面调试；服务端未配置跨源 CORS，不要把另起端口的 Web dev server 当作完整联调环境。管理端发布构建必须保留 `--base-href=/admins/` 与 `--no-web-resources-cdn`，推荐直接使用上述 `frontend-build` 入口。

## 日常测试与构建入口

| 目标 | 入口 | 说明 |
|---|---|---|
| 服务端编译/测试 | `cd pandora_server` 后 `./mvnw.cmd test`（Windows）或 `./mvnw test` | 运行单元与数据库测试；涉及 MySQL 的测试使用 `test` profile，默认库 `pandora_test`（可用 `TEST_DB_NAME` 覆盖），需先在本机 MySQL 建好该隔离测试库。 |
| 服务端完整回归（含 MySQL） | `python scripts/ci/run_checks.py backend` | 执行 `clean verify`、覆盖率报告与产物校验。需设置 `PANDORA_MYSQL_TEST=true` 并提供隔离的 `pandora_test` 系数据库环境（`DB_HOST/DB_PORT/DB_NAME/DB_USER/DB_PASSWORD`、`TEST_DB_NAME`、`TEST_MIGRATION_DB_NAME`）；脚本按正式离线顺序准备库。 |
| 客户端静态检查与测试 | `python scripts/ci/run_checks.py frontend` | 依次执行 `pub get --enforce-lockfile`、格式检查、`flutter analyze`、`flutter test --coverage` 和覆盖率汇总；也可在 `pandora_actions/` 单独运行 `flutter test`。 |
| 契约与规格检查 | `python scripts/ci/run_checks.py contract` / `specs` / `infrastructure` | `contract` 需独立 `CI_DB_*` 测试库（库名 `pandora_ci` 或 `pandora_ci_<suffix>`）；`specs` 需 OpenSpec 1.14.1；说明见 [scripts/ci/README.md](scripts/ci/README.md)。 |
| 管理端 Web 发布构建 | `python scripts/ci/run_checks.py frontend-build` | 先生成 `pandora_server/src/resources/static/admins/`，打包后端时进入 jar；包含字体分片、本地 CanvasKit、预压缩和入口隔离校验。 |
| 员工端 APK 发布构建 | `python scripts/build-field-apk.py --dart-define-from-file=<json>` | 产物输出到 `outputs/`；顺序与插件校验见上文。 |
| 后端可部署包 | `cd pandora_server` 后 `./mvnw clean verify`（或 `scripts/ci/run_checks.py backend`） | 生成 `target/server-<版本>.jar`；根目录 `Dockerfile` 只装载该 jar，要求管理端 Web 先构建并打入资源。 |
| OpenAPI 刷新与客户端生成 | 契约有变更时使用带 `CI_DB_*` 的 `python scripts/ci/check_contract.py --refresh`，随后如需单独重生成运行 `bash scripts/generate-clients.sh` | 服务端导出到 `pandora_server/openapi.json`，复制到 `pandora_actions/openapi/openapi.json` 后生成 `lib/core/api/generated/`；不要手改生成代码。 |

## OpenSpec 与材料链接

- [OpenSpec 主规格索引](openspec/README.md)｜[变更与归档索引](openspec/changes/README.md)｜[规格目录](openspec/specs/)
- 接口：[API 契约规范](openspec/specs/standard--backend-api-contract/spec.md)｜[服务端 OpenAPI](pandora_server/openapi.json)｜[客户端 OpenAPI](pandora_actions/openapi/openapi.json)｜[CI 契约链路说明](scripts/ci/README.md)
- 安全：[安全测试运行说明与清单](security/README.md)｜[安全测试用例方案（AUTH/ACL/SQL/FILE 共 56 条）](openspec/changes/archive/2026-12-20-add-security-tests/Pandora后端安全测试方案.md)
- 性能：[性能资产与复现说明](performance/README.md)｜[统一压测最终报告](openspec/changes/archive/2026-12-20-add-load-test-business-flows/performance-report.md)
- 子工程：[服务端 README](pandora_server/README.md)｜[客户端 README](pandora_actions/README.md)
- 关键规格：[任务](openspec/specs/backend--task/spec.md)｜[日志](openspec/specs/backend--journal/spec.md)｜[AI 报告](openspec/specs/backend--ai-report/spec.md)｜[客户](openspec/specs/backend--customer/spec.md)｜[权限](openspec/specs/backend--role-permission/spec.md)｜[用户与认证](openspec/specs/backend--user/spec.md)｜[部署](openspec/specs/standard--backend-containerized-deployment/spec.md)｜[自包含构建](openspec/specs/standard--self-contained-build/spec.md)
