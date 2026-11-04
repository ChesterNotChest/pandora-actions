# Design

## Context

`backend--daily-item` 的主规格已经把 `GET /api/daily-items` 的两个范围边界定义为必填，并要求缺失、格式错误或倒置返回 `VALIDATION_FAILED`。现有控制器为了保留认证优先级，使用 `@RequestParam(required = false) String` 接收原始文本，在 `permissions.currentActor(token)` 之后手工解析并校验；因此不能简单把 Spring 的运行时必填打开，否则缺参会在进入控制器前变成 400，未认证请求不再返回 401。

OpenAPI 由控制器派生，存在服务端与客户端两份快照，并由此生成共享 Dart 客户端。当前生成器会把 `date-time` format 映射成 Dart `DateTime`；一旦范围参数带该 format，客户端就会在编码阶段重排或丢失原始毫秒文本，无法保持服务端要求的文本级 3 位小数校验。范围参数必须继续是普通 `String`。

本变更只修正外部契约表达和相应回归，不改变数据模型、Service、Repository、路由或错误族。

## Goals / Non-Goals

**Goals:**

- 两份 OpenAPI 快照都把两个范围边界声明为 `required: true` 的 `string` 查询参数。
- 共享生成客户端的对应参数保持 `String`，并体现必填调用语义；不出现 `DateTime` 或被截断的毫秒文本。
- 保留认证先于范围解析的顺序：未认证的缺参请求返回 401，已认证的缺参请求才返回字段级 400。
- 用现有契约测试与 API 测试守住上述行为，不手工编辑快照或生成客户端。

**Non-Goals:**

- 不把 `@RequestParam(required = false)` 改成 `required = true`，不改变控制器手工解析路径。
- 不添加 `date-time` format，不把查询参数改成 `OffsetDateTime` 或 `Instant`。
- 不改变左闭右开、稳定排序、空数组、owner 过滤、统一响应体或错误码。
- 不新增分页、跨度上限、数据库迁移、权限矩阵项、前端页面或业务调用点。

## Decisions

### D1：只增加 OpenAPI 必填标记，保留运行时可选接收

在 GET 的两个 `String` 参数上使用 `@Parameter(required = true)`，保留 `@RequestParam(required = false)` 和现有的 `parseInstant`。`@Parameter` 只影响 OpenAPI 文档生成，Spring MVC 仍会调用控制器，控制器先认证、后解析，从而同时满足「契约必填」与「认证优先」。

替代方案是把 `@RequestParam` 改为 `required = true`。该方案会让 Spring 在控制器调用前抛出缺参异常，未认证的缺参请求得到 400 而不是 401，违反既有认证合同；不采用。

### D2：范围参数保持 String，拒绝 date-time format

不为查询参数声明 `format: date-time`，也不使用能触发该 format 的 `OffsetDateTime`/`Instant` 参数类型。服务端继续接收原始字符串，由 `BusinessTime` 解析并保留最多 3 位小数；生成客户端因此保持 `String`，调用方可以原样传递带偏移和毫秒的文本。

替代方案是添加 `@Schema(type = "string", format = "date-time")`。它能让契约表达时间语义，但生成器会产出 Dart `DateTime`，在序列化时改变文本形态并绕开服务端的原始文本校验；与本变更目标冲突，不采用。

### D3：由派生流程重生成，不手改快照和客户端

实现完成后以 `python scripts/ci/check_contract.py --refresh` 从测试 profile 的实际服务端导出 OpenAPI，刷新两份快照，再执行 `scripts/generate-clients.sh` 和 `flutter analyze --no-pub`。随后用不带 `--refresh` 的同名命令检查漂移和生成目录。若环境缺少独立 MySQL 或 Flutter，使用仓库既有的 refresh-client CI 产物；不得手工编辑 JSON 或生成 Dart。

生成器对 required 查询参数仍可能产出可空 Dart 类型（例如 `required String?`），这是生成器约定：它保证调用点必须提供参数，但不保证运行期非空。本变更不手改生成物来强制非空；服务端仍按字段校验兜底，并在风险中记录该限制。

### D4：认证先于边界校验作为独立回归

`missingRangeParamsStillAuthenticateFirst` 用无 Bearer、无范围参数的请求断言 401 `UNAUTHENTICATED` 且 Service 零交互；`rangeRequiresBothBoundsAndFromBeforeTo` 用有效 Bearer 分别缺一个边界，断言 400 `VALIDATION_FAILED` 和字段定位。两者共同固定顺序：认证失败优先于参数缺失，认证成功后才进入参数校验。

### D5：契约测试继续读取两份快照

`DailyItemOpenApiContractTest::rangeBoundsAreRequiredStrings` 逐份读取服务端与客户端快照，断言两个边界的 `in=query`、`required=true`、schema `type=string`、schema 不含 `format`；`generatedDailyItemRangeUsesRequiredStrings` 直接检查 Dart 生成方法的参数声明。

## Risks / Trade-offs

- **生成器可空类型**：`required String?` 只强制调用点传参，仍可显式传 `null`。这是生成器限制，不在本变更手改；若未来需要非空 Dart 类型，应单独立项调整生成器或增加客户端校验。
- **format 回漂**：若有人为了「时间语义」重新加上 `date-time` format，生成客户端会变回 `DateTime`。契约测试必须保留「无 format」断言，代码评审也需检查。
- **认证顺序回退**：若改为 `@RequestParam(required = true)`，缺参的未认证请求会变成 400。必须保留 `missingRangeParamsStillAuthenticateFirst`，且不能用只测已认证请求的用例替代。
- **生成环境依赖**：契约刷新需要独立 MySQL 和 Flutter；本机不可用时只能走 CI 产物。手工补快照会造成两份契约与真实导出漂移，禁止采用。
- **客户端调用点**：新增必填命名参数会影响未传参的调用；前端分支现有调用已传入字符串形式的两个边界，合并后仍需验证编译和实际请求编码。
- **工作区并发修改**：当前工作区已有未提交的关联实现与生成物变化；实施与提交时必须先甄别归属，避免把无关生成文件或 Service 注释混入本变更。
