# pandora_server

Pandora Actions 的 **服务端**。Java + Spring Boot + MySQL。

> 管理后台的**界面**不在本工程内 —— 它在 `../pandora_actions/`（Flutter）。
> 本工程只提供 API 与管理端 Web 产物的静态托管。

---

## 目录结构（非标准布局）

```
pandora_server/
├── src/
│   ├── com/pandora/server/
│   │   ├── controller/     请求接入层：校验、调用 service、组装响应
│   │   ├── services/       业务逻辑层：Service 门面、Module 实现与事务边界
│   │   ├── repositories/   数据访问层：Spring Data JPA
│   │   ├── schema/         持久化数据形状：实体、枚举
│   │   ├── requests/       接口通讯形状：请求、响应 DTO、统一响应体
│   │   ├── tests/          测试（与上面五层平级）
│   │   └── PandoraServerApplication.java
│   └── resources/
│       ├── application.yml
│       ├── application-{dev,test,prod}.yml
│       └── db/migration/   Flyway 迁移脚本
├── pom.xml
└── mvnw / mvnw.cmd        Maven Wrapper（无需本机安装 Maven）
```

### ⚠️ 这不是标准的 Maven 布局

标准布局是 `src/main/java` + `src/test/java`。本工程**有意**改成 `src/` 直接承载源码、
`tests` 与其他五层平级。`pom.xml` 中通过 `sourceDirectory` / `testSourceDirectory`
显式配置。

目录职责以 `../openspec/specs/standard--backend-server-foundation/spec.md` 与
`../openspec/specs/standard--backend-data-access/spec.md` 为准。控制器只调用 Service 门面；
身份校验、资源权限判定与事务边界在 Service 的公开方法上。复杂实现可拆到同领域
Module，跨领域调用对方的实现。每张业务实体表或关联表分别对应一个仓储文件与
一个实体文件；接口请求与响应使用 `requests/` 中的形状。

**两条代价，知情后使用：**

1. **IDE 需要手工标记源码根**。在 IntelliJ IDEA 中：
   - 右键 `src` → Mark Directory as → **Sources Root**
   - 右键 `src/com/pandora/server/tests` → Mark Directory as → **Test Sources Root**

   不标记的话 IDE 会把所有文件当普通文件，没有代码补全和跳转。

2. **测试类与被测类不在同一个包**，因此**包级私有（package-private）成员的访问权限会丢失**。
   `com.pandora.server.tests.controller.UserControllerTest` 与
   `com.pandora.server.controller.UserController` 不同包。现代 Spring 代码普遍使用
   `public` + 构造器注入，实际影响很小；确有需要时可用 `ReflectionTestUtils` 绕过。

`pom.xml` 中的 `maven-compiler-plugin` 显式排除了 `tests` 包 —— 因为 `sourceDirectory`
是 `src`，不排除的话测试类会被当成主源码编译一次。

---

## 构建与运行

```bash
./mvnw compile          # 编译
./mvnw test             # 测试
./mvnw spring-boot:run  # 本地启动（默认 dev profile）
```

不需要本机安装 Maven —— Wrapper 会自行下载。

仓储查询测试（`OrganizationSummaryQueryTest`）会连 `test` profile 的数据库执行真实 SQL，
默认库名为 `pandora_test`（可用 `TEST_DB_NAME` 覆盖），需先在本机 MySQL 建好该库；
CI 的 backend 作业以 MySQL 服务提供同名库，不使用开发库或契约库。

---

## 数据库

### 迁移由 Flyway 管理，**不靠 JPA 自动建表**

```yaml
spring.jpa.hibernate.ddl-auto: validate   # 只校验，绝不改动
```

`ddl-auto: update` 在生产环境是经典事故源：它会悄悄改表、改不动就跳过、且没有回滚。
本项目用 Flyway 换掉它，代价是改表必须写迁移脚本。

### ⚠️ 迁移脚本只增不改

已执行过的脚本**永不修改**，结构变更一律以新增脚本表达（`V2__xxx.sql`）。
修改历史脚本会导致各环境数据库状态不一致，且 Flyway 校验会失败。

### 环境变量

生产环境**没有默认值**，缺任何一项都会启动失败 —— 这是刻意的，
避免用本机默认值静默连上生产库。

| 变量 | 说明 | dev 默认 |
|---|---|---|
| `DB_HOST` | 数据库主机 | `localhost` |
| `DB_PORT` | 端口 | `3306` |
| `DB_NAME` | 库名 | `pandora` |
| `DB_USER` | 用户名 | `root` |
| `DB_PASSWORD` | 口令 | 空 |
| `BUSINESS_ZONE` | 业务日/自然月固定偏移，`±HH:MM`，范围 `-12:00..+14:00` | `+08:00` |
| `SERVER_PORT` | 服务端口 | `8080` |

> 所有表示瞬时的持久化值与 API 传输均使用 UTC；`BUSINESS_ZONE` 只决定
> “哪一天/哪个月”，不改变存储。API 时刻必须带 `Z` 或 `±HH:MM`，小数位最多
> 3 位；响应固定 `yyyy-MM-dd'T'HH:mm:ss.SSSZ`。`journal.business_date`、
> `ai_report.report_date` 等 DATE 字段保持日期语义。名称/详情上限按 Java
> `String.length`（UTF-16 代码单元）计，分别为 200/20,000。

启动生产环境：

```bash
./mvnw spring-boot:run -Dspring-boot.run.profiles=prod
```

---

## 接口

### 统一响应体

成功与失败**同构**，客户端只需一套解析逻辑：

```json
{ "success": true,  "data": { },  "error": null }
{ "success": false, "data": null, "error": { "code": "NOT_FOUND", "message": "...", "fields": {} } }
```

`error.fields` 契约上**永不为 null**，客户端不必做空判断。

### 全局异常处理

任何未捕获的异常都以统一结构返回，响应体中**不含**堆栈、异常类名或内部路径；
完整堆栈写入服务端日志。

### 健康检查

```
GET /actuator/health
```

`show-details: always` 已开启，数据库不可用时可直接定位到是哪个依赖。

---

## 当前状态

服务端已落地权限矩阵、用户与 AI 报告、目标与日志、部门/团队/用户—部门组织模块，以及任务、任务—用户与用户—团队模块。各模块的业务合同见 `../openspec/specs/backend--*/spec.md`，迁移脚本位于 `src/resources/db/migration/`。

组织与任务模块都从共享 `CurrentActorPort` 取得身份、从 `UserFactsPort` 取得职位与用户事实，不再接受客户端自报用户标识。**认证模块本身仍未接线**：生产侧取不到身份时统一返回 `401 UNAUTHENTICATED`，联调前需要认证模块提供真实凭据。

见 `../openspec/changes/archive/2026-09-19-bootstrap-scaffold/` 与 `../QUESTIONS.md`。
