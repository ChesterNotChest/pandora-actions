# standard--backend-api-contract Specification

## Purpose

接口定义如何只有一份且不漂移：对外资源路径与分页参数、分页结果使用统一约定；具体端点与字段由服务端实现派生、随版本库提交的 OpenAPI 固定，业务规格保留端点对应的业务输入输出语义，不维护第二份机器接口定义；两端据此生成客户端而不手写，导出与生成的链路本身由持续集成把关。

## Requirements

### Requirement: 契约导出
服务端 SHALL 能导出机器可读的 OpenAPI 契约文档，并 SHALL 将该文档提交至版本库。

#### Scenario: 导出契约
- **WHEN** 执行契约导出
- **THEN** 生成符合 OpenAPI 规范的契约文件，内容覆盖当前已实现的全部接口

#### Scenario: 契约变更可见
- **WHEN** 接口发生增删改后重新导出契约
- **THEN** 契约文件在版本控制中出现可见差异，接口变更可被评审

#### Scenario: 契约与服务端实现同源
- **WHEN** 契约导出完成
- **THEN** 契约内容由服务端实现直接派生，而非手工维护的第二份定义

#### Scenario: 端点与字段细节不重复维护
- **WHEN** 需要一个具体端点、请求参数或响应字段的定义
- **THEN** 机器路径、类型、可空性与生成客户端以提交的 OpenAPI 为准；业务规格可列出端点、请求字段和响应字段以约束业务语义、权限、校验顺序与数据效果，不另造与实现漂移的机器定义

### Requirement: 对外集合资源路径使用英文复数
服务端对外集合资源 SHALL 使用 `/api/` 前缀加英文复数资源名；嵌套关系资源 SHALL 以复数的关系资源段表达，例如 `/api/teams/{teamId}/members`。单对象读取、动作、登录认证、健康检查，以及计数、汇总、派生视图等非集合端点 SHALL NOT 为套用复数规则而改名；既有路径 SHALL NOT 仅因本约定批量重命名，个别纠正按独立变更处理。

#### Scenario: 集合资源使用复数
- **WHEN** 审查一个集合读取或集合维护端点
- **THEN** 其资源段为英文复数，例如 `/api/tasks`、`/api/teams/{teamId}/members`

#### Scenario: 非集合端点不套复数
- **WHEN** 端点用于单对象读取、动作、登录认证、健康检查或计数/汇总/派生视图
- **THEN** 路径不因本条改成复数，也不为此新增改名工程

#### Scenario: 既有路径不批量重命名
- **WHEN** 既有路径已可用但不属于本次新增接口
- **THEN** 不因本约定批量重命名；个别纠正按独立变更处理

### Requirement: 分页读取使用统一参数与结果
分页集合读取 SHALL 使用整数查询参数 `page` 与 `size`：`page` 从 0 开始，省略时为 0；`size` 省略时为 20，合法范围为 1–100。

分页结果 SHALL 使用 `items`、`page`、`size`、`total`、`last` 五个字段：`items` 为本页条目且无匹配时为空数组，`page`、`size` 为本次实际采用的值，`total` 为过滤后的总条数，`last` 为当前页之后是否已无更多条目的显式判据。

固定数量的首页 top10、单对象、汇总以及资源规格既有的完整关系集合等非分页读取 SHALL 保持既有业务形状，不因本条新增分页。

#### Scenario: 省略分页参数
- **WHEN** 分页读取请求未给出 page 或 size
- **THEN** 按 page=0、size=20 读取，响应回显实际采用的 page 与 size

#### Scenario: 合法页大小边界
- **WHEN** 分页读取请求给出 size=1 或 size=100
- **THEN** 按给定页大小读取，属于 1–100 的合法范围

#### Scenario: 分页结果字段
- **WHEN** 审查任一分页读取响应
- **THEN** 结果含 items、page、size、total、last；无匹配时 items 为空数组，last 显式表示当前页之后是否还有条目

#### Scenario: 非分页读取不新增分页
- **WHEN** 端点按既有业务返回首页 top10、单对象、汇总或完整关系集合
- **THEN** 不因本条添加 page/size，也不改成分页结果

### Requirement: 时刻使用显式偏移输入与 UTC Z 毫秒输出
所有表示绝对时刻的请求字段 SHALL 接受带显式 UTC offset 的 ISO 8601 值（`Z` 或 `±HH:MM`）；缺少 offset 或小数秒超过 3 位 SHALL 返回 `VALIDATION_FAILED`，SHALL NOT 静默按服务端时区解释或截断。所有时刻响应 SHALL 输出 UTC `Z` 且固定 3 位小数毫秒。`YYYY-MM-DD` 日期字段 SHALL 保持日期语义，不转成时刻。

#### Scenario: 带偏移输入归一为 UTC
- **WHEN** 请求提交 `2026-10-01T08:00:00.123+08:00`
- **THEN** 服务端按同一瞬时接受，并在响应中输出 `2026-10-01T00:00:00.123Z`

#### Scenario: 缺少偏移被拒绝
- **WHEN** 请求提交不带 `Z` 或 `±HH:MM` 的时刻
- **THEN** 返回 `VALIDATION_FAILED` 并定位该字段，不按 JVM 或数据库会话时区猜测

#### Scenario: 响应统一为 UTC 毫秒
- **WHEN** 检查任一绝对时刻响应字段
- **THEN** 值以 `Z` 结尾且小数秒固定 3 位，不使用本地无偏移时间

#### Scenario: 日期字段不转时刻
- **WHEN** 请求或响应包含 `YYYY-MM-DD` 业务日期
- **THEN** 字段保持日期字符串，不附加时间或偏移

#### Scenario: 超过毫秒精度被拒绝
- **WHEN** 请求提交超过 3 位小数秒的时刻
- **THEN** 返回 `VALIDATION_FAILED`，不静默截断为毫秒

### Requirement: 两端由契约生成 API 客户端
员工端与管理端 SHALL 基于契约使用同一份生成的 API 客户端代码，SHALL NOT 手工编写接口调用与数据传输对象，也 SHALL NOT 为同一服务端契约复制两套等价生成物。

#### Scenario: 生成客户端
- **WHEN** 基于最新契约执行客户端生成
- **THEN** 产出一份与契约一致的 API 客户端代码，员工端与管理端共同引用

#### Scenario: 契约更新后未重新生成
- **WHEN** 契约已更新但共享客户端未重新生成
- **THEN** 两端的构建或契约校验失败，而非静默使用过期客户端

#### Scenario: 生成产物可重新生成
- **WHEN** 删除已生成的客户端代码并重新执行生成
- **THEN** 得到等价结果，不存在只能手工维护的部分

### Requirement: 契约链路纳入持续集成
持续集成 SHALL 校验契约导出与客户端生成的链路可用，链路失败时 SHALL 阻断构建。

#### Scenario: 链路失败阻断构建
- **WHEN** 契约格式错误或生成器配置失效
- **THEN** 持续集成任务失败，并给出可定位到具体原因的失败信息

#### Scenario: 骨架期链路完整
- **WHEN** 服务端仅有健康检查等基础端点时
- **THEN** 契约导出与客户端生成链路依然完整可用，不因端点稀少而跳过或降级

#### Scenario: 契约漂移被检出
- **WHEN** 服务端接口已变更但提交的契约文件未同步更新
- **THEN** 持续集成任务失败，指出契约与实现不一致

### Requirement: 生成工具链保持 SDK 一致

客户端生成 SHALL 使用所选 Flutter SDK 自带的 Dart，并报告所用工具路径与版本。所需 Dart 不存在时 SHALL 明确失败，SHALL NOT 静默借用 PATH 中其他 SDK；指定路径包含空格或经符号链接进入 SDK 时，仍 SHALL 保持同一 SDK。

#### Scenario: PATH 中有另一份 Dart
- **WHEN** 开发者指定 Flutter SDK，而 PATH 中的 Dart 属于另一个安装
- **THEN** 生成器使用指定 Flutter SDK 自带的 Dart，依赖解析继续遵守锁文件

#### Scenario: 缺少配对 Dart
- **WHEN** 所选 Flutter SDK 中找不到可运行的 Dart
- **THEN** 生成在修改客户端契约前失败，并给出所缺工具的定位信息

### Requirement: 分页偏移溢出不得导致服务端错误

服务端 SHALL 用长整型计算分页偏移 `(long) page * size`。对使用 JPA `PageRequest` 或等价整型偏移接口且 `offset > Integer.MAX_VALUE` 的请求，服务端 SHALL 在发起分页查询前返回 HTTP 400 `VALIDATION_FAILED`，由 `error.fields.page` 指明页码无效。已使用长整型短路的既有端点 SHALL 在 `offset >= total` 或 `offset > Integer.MAX_VALUE` 时返回既有 HTTP 200 空分页响应（`items` 为空、`last=true`），不得改为 400 或调用整型偏移分页查询。任何端点 MUST NOT 因偏移溢出返回 500；合法范围内的分页结果、`total` 与 `last` 保持不变。

#### Scenario: 任务列表超大页码被拒绝

- **WHEN** 已认证用户请求 `GET /api/tasks?page=2147483647&size=20`
- **THEN** 返回 HTTP 400、`success=false`、`data=null`、`error.code=VALIDATION_FAILED`，`error.fields.page` 非空；不返回 500、堆栈或 SQL 细节，任务数据不变

#### Scenario: 页码与页大小乘积溢出被拒绝

- **WHEN** 已认证用户请求 `GET /api/tasks?page=2147483647&size=2147483647`
- **THEN** 返回 HTTP 400、`success=false`、`data=null`、`error.code=VALIDATION_FAILED`，`error.fields.page` 非空；不返回 500、堆栈或 SQL 细节，任务数据不变

#### Scenario: 其余整型分页入口拒绝溢出偏移

- **WHEN** 已认证用户请求部门列表、团队列表、人员表格列表、劳动合同列表、组织归档列表、任务归档列表、任务历史列表或候选任务列表，并提交使 `(long) page * size > Integer.MAX_VALUE` 的 `page`/`size`
- **THEN** 各入口在发起分页查询前返回 HTTP 400（服务层调用为 `VALIDATION_FAILED`）且 `error.fields.page` 指明页码无效，不返回 500、堆栈或 SQL 细节，数据不变

#### Scenario: 既有越界空分页端点保持成功响应

- **WHEN** 在已按长整型判断越界并返回空分页的客户对接列表请求 `page=2147483647&size=20`（总数小于偏移）
- **THEN** 仍返回 HTTP 200、原 `total`、空 `items`、回显 `page`/`size` 且 `last=true`，不改为 500 或 400

#### Scenario: 短路分页端点在超大总数下仍安全空分页

- **WHEN** 评论、日志、标签、审计日志、客户、客户任务、客户用户、目标、通知或客户对接等已使用长整型短路的端点，其过滤后总数大于 `offset > Integer.MAX_VALUE`
- **THEN** 返回成功空分页（`items` 为空且 `last=true`），保持既有 HTTP 200/成功结果，不调用整型偏移分页查询、不抛出 `ArithmeticException` 或返回 500

## 边界

本规格不规定非法或越界 `page` / `size`（例如负数、0、超过 100）是拒绝还是裁剪；该行为沿用各端点既有实现，已有更具体规格者从其规定，本约定不据此统一或扩大决定。具体端点、方法、请求/响应字段与 OpenAPI 中的参数约束以同源导出的契约文档为准，本规格不重复列举。

## CodeArts 关联

本次新增的对外资源路径与分页共同约定尚未单独同步到 CodeArts；以下保留既有契约链路关联，新增约定以本规格正文为准。

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 公共能力 | Epic | [71163317 &#91;非功能性需求&#93;公共基础与工程规范](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317) | 两端由契约生成 API 客户端、分页读取使用统一参数与结果、契约导出、契约链路纳入持续集成、对外集合资源路径使用英文复数、时刻使用显式偏移输入与 UTC Z 毫秒输出、生成工具链保持 SDK 一致、分页偏移溢出不得导致服务端错误 |
| 公共能力 | Feature | [71163410 接口契约链路](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163410) | 两端由契约生成 API 客户端、分页读取使用统一参数与结果、契约导出、契约链路纳入持续集成、对外集合资源路径使用英文复数、时刻使用显式偏移输入与 UTC Z 毫秒输出、生成工具链保持 SDK 一致、分页偏移溢出不得导致服务端错误 |
| 公共能力 | Story | [71163411 服务端派生并提交契约](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163411) | 契约导出 |
| 公共能力 | Story | [71163412 两端共用一份契约生成客户端](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163412) | 两端由契约生成 API 客户端 |
| 公共能力 | Story | [71163413 契约链路纳入持续集成](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163413) | 契约链路纳入持续集成 |
| 公共能力 | Story | [71305943 接口契约路径分页与时刻](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71305943) | 对外集合资源路径使用英文复数、分页读取使用统一参数与结果、时刻使用显式偏移输入与 UTC Z 毫秒输出、生成工具链保持 SDK 一致、分页偏移溢出不得导致服务端错误 |
