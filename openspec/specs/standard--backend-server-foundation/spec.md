# standard--backend-server-foundation Specification

## Purpose

服务端的地基：分层的目录结构与各层职责、所有业务接口共用的统一响应体、按错误族映射且不泄露内部信息的异常处理、组织维护请求按字段格式、基准操作资格与引用存在性的统一判定顺序、身份与权限判定所在的服务层、健康检查端点，以及按环境分离的配置。

## Requirements

### Requirement: 分层目录结构
服务端工程 SHALL 采用「源码根目录 / 基础包 / 六个平级子目录」的布局，六个子目录分别为 `controller`、`services`、`repositories`、`schema`、`requests`、`tests`。

#### Scenario: 目录层级符合约定
- **WHEN** 检查服务端源码目录
- **THEN** `controller`、`services`、`repositories`、`schema`、`requests`、`tests` 位于同一层级之下

#### Scenario: 构建工具能定位源码
- **WHEN** 执行服务端构建
- **THEN** 主源码与测试源码均被正确编译，不出现「找不到源文件」或「测试未被发现」的错误

#### Scenario: 分层职责清晰
- **WHEN** 审查各层目录中的类
- **THEN** `controller` 只负责请求接入与响应组装，`services` 承载业务逻辑，`repositories` 只负责数据访问

#### Scenario: 领域目录与业务规格对应
- **WHEN** 在 services、repositories 或 tests 下安排业务领域目录
- **THEN** 遵循 standard--code-style 的唯一 backend SPEC 对应及 XxxModule/XxxRepository/XxxTest 命名；公共和完整跨域内容按该规范安排，不创建无规格归属的汇总 Module

#### Scenario: 仓储与测试没有门面层
- **WHEN** 按业务领域归类仓储与测试
- **THEN** 原文件直接进入对应 XxxRepository/XxxTest 目录，仓储保持数据访问职责，测试保持原用例和构建发现，不增加门面或调度层

### Requirement: 服务层分为门面与模块

每个领域 SHALL 有一个 `XxxService` 充当**门面**：对 `controller` 提供入口，并持有事务边界。

`XxxModule` SHALL 指同一领域的目录/Java 包 `XxxModule/`，不是名为 `XxxModule.java` 的单个实现类。模块只对应一份 `backend--*` 业务规格，容纳其既有实现、规则、窄接口和辅助类；Module、Repository、Test 三类目录的唯一命名对应及公共目录例外引用 `standard--code-style` 的“后端领域目录与业务规格一一对应”。

`services/` 根部 SHALL 展示 Service 门面及必要的公开事务阶段；实现和辅助类归入所属领域目录。公共基础及跨领域窄事实归 `services/shared/`；包说明文件 `package-info.java` 保留在对应包内。

#### Scenario: 门面是 controller 的唯一入口
- **WHEN** 检查任一 `controller`
- **THEN** 它只调用 `Service`，不直接调用 `Module` 或 `repositories`

#### Scenario: 拆分后对外行为不变
- **WHEN** 一个 `Service` 被拆成门面与 `Module`
- **THEN** 原 Service 的业务公开方法、重载与对外行为不变，`controller` 仍调用原 Service 入口；领域包搬移只调整必要的 package/import 和构造器接线，不改控制器业务流程或 HTTP 合同

当该领域的逻辑复杂到需要拆分时，实现 SHALL 归入对应的 `XxxModule/`；此时 `Service` 只保留入口、事务边界与编排。既有实现和辅助类 SHALL 优先整文件搬入所属领域包，只提取必要门面，SHALL NOT 为模块化而机械增加逐方法、逐动作的实现文件。逻辑不复杂时可以不拆 —— 那时 `Service` 兼作实现。

#### Scenario: 事务边界在门面
- **WHEN** 检查事务注解的位置
- **THEN** 它标在 `Service` 的公开方法上，`Module` 不自行开启事务

### Requirement: 跨领域调用走实现层

一个领域调用另一个领域时，SHALL 调到对方的**实现** —— 对方有 `XxxModule/` 的，注入并调用该领域包内实际提供能力的实现类；未拆分的领域调用其 `Service`（它此时就是实现）。SHALL NOT 为此再增加一个汇集所有实现的 `XxxModule.java` 转发类。

SHALL NOT 为了调用而先穿过对方的门面再转一手：那会让门面退化成纯转发，并在调用链上平白多一层。

#### Scenario: 调用已拆分的领域
- **WHEN** 一个 Service 需要另一个已拆分的领域的能力
- **THEN** 它注入并调用对方 `XxxModule/` 包内对应的实现类

#### Scenario: 调用未拆分的领域
- **WHEN** 一个 Service 需要另一个未拆分领域的能力
- **THEN** 它注入并调用对方的 `Service`（该领域没有 `Module`）

### Requirement: 统一响应体
所有业务接口 SHALL 返回统一结构的响应体，包含状态标识、数据载荷与错误信息字段。

分阶段业务已提交部分结果但后续阶段失败时，失败响应 MAY 在 `data` 保留已提交结果；具体载荷与事务效果 SHALL 由对应业务规格定义。日志保存与报告生成的组合响应引用 `backend--journal`，外层失败标识和 HTTP 状态仍 SHALL 表示失败阶段。

#### Scenario: 成功响应
- **WHEN** 调用任一成功返回数据的接口
- **THEN** 响应体为统一结构，数据位于约定的数据字段中

#### Scenario: 失败响应
- **WHEN** 调用任一以失败告终的接口
- **THEN** 响应体为统一结构且与成功响应同构，错误信息位于约定的错误字段中，同时 HTTP 状态码语义正确

### Requirement: 全局异常处理
服务端 SHALL 集中处理未被捕获的异常，SHALL NOT 向客户端泄露堆栈信息、异常类名或内部实现细节。

#### Scenario: 未预期异常
- **WHEN** 任一接口抛出未预期的运行时异常
- **THEN** 返回统一结构的失败响应，响应体中不含堆栈或异常类名，且服务端日志中记录了完整堆栈

#### Scenario: 请求参数校验失败
- **WHEN** 请求参数不满足校验规则
- **THEN** 返回统一结构的失败响应，并指明校验失败的具体字段

#### Scenario: 请求的资源不存在
- **WHEN** 请求一个不存在的资源
- **THEN** 返回统一结构的失败响应，HTTP 状态码为 404 语义，且不暴露内部路径或查询细节

### Requirement: 健康检查端点
服务端 SHALL 提供健康检查端点，用于探活与部署验证。

#### Scenario: 服务与依赖均正常
- **WHEN** 请求健康检查端点且全部依赖可用
- **THEN** 返回表示健康的状态

#### Scenario: 数据库不可用
- **WHEN** 请求健康检查端点但数据库连接失败
- **THEN** 返回表示不健康的状态，并指明是哪一个依赖不可用

### Requirement: 分环境配置
服务端配置 SHALL 按环境分离，并 SHALL 通过运行时的环境标识选择生效配置。

#### Scenario: 切换环境
- **WHEN** 以不同环境标识启动服务
- **THEN** 加载对应环境的配置，且未被覆盖的公共配置依然生效

#### Scenario: 敏感信息不落版本库
- **WHEN** 检索版本库中的配置文件
- **THEN** 不存在明文的数据库口令、密钥或其他凭据，此类值均来自环境变量

### Requirement: 业务失败按统一错误族映射
服务端 SHALL 把可预期的业务失败映射到统一响应体中的结构化错误；每类错误 SHALL 带稳定的 code、语义正确的 HTTP 状态与面向使用者的安全 message，同一类失败在不同接口保持一致：

#### Scenario: 稳定错误码按错误族统一
- **WHEN** 任一业务接口出现下表对应的失败
- **THEN** 使用该族的固定 code 和 HTTP 语义；各表补充触发条件与事务效果，不以中文族名代替响应 code

| 错误族 | code | HTTP 语义 | 对外行为 |
|---|---|---|---|
| 参数校验失败 | `VALIDATION_FAILED` | 400 | 指明失败字段 |
| 未认证或凭据无效 | `UNAUTHENTICATED` | 401 | 统一文案，见 `backend--user` |
| 已认证但无权限 | `FORBIDDEN` | 403 | 与「不存在」区分 |
| 对象不存在 | `NOT_FOUND` | 404 | 不暴露内部细节 |
| 状态或唯一性冲突 | `STATE_CONFLICT` | 409 | 说明冲突，不改写数据 |
| 过频或触发防护 | `RATE_LIMITED` | 429 | 见 `backend--user` |
| 外部 AI 依赖失败 | `AI_UPSTREAM_FAILED` | 502 | 配置缺失、调用失败或输出不合格，不伪装生成成功 |
| 其他依赖或未预期异常 | `INTERNAL_ERROR` | 500 | 不含堆栈或内部连接信息，安全日志保留排查依据 |

日志保存与报告失败的业务衔接引用 `backend--journal` 的「日志原文保存独立于报告生成」，本标准只提供其采用的错误族。

#### Scenario: 不存在与无权限区分
- **WHEN** 分别请求一个不存在的对象与一个存在但无权访问的对象
- **THEN** 前者返回不存在语义，后者返回无权限语义，两者的 code 不同

#### Scenario: 集合与详情判据一致
- **WHEN** 同一对象先出现在集合读取的过滤结果中再按标识读取详情
- **THEN** 两处对权限与存在性的结论一致，不因入口不同而改变语义

#### Scenario: 内部 AI 错误被区分
- **WHEN** AI 分析依赖失败
- **THEN** 返回可识别的内部依赖或 AI 失败 code，不把它伪装成校验失败或对象不存在

#### Scenario: 校验失败带字段
- **WHEN** 请求参数不满足校验规则
- **THEN** 返回统一结构并指明校验失败的具体字段

### Requirement: 请求判定按字段格式、基准资格、引用存在性排序
服务端处理部门、团队及其成员关系的创建、新增与维护请求时 SHALL 先校验字段格式，再判定不依赖目标记录的基准操作资格，最后校验引用目标是否存在。字段格式失败 SHALL 返回 `VALIDATION_FAILED`，且不读取目标。基准资格失败 SHALL 返回 `FORBIDDEN`；即使目标不存在也 SHALL NOT 改为 `NOT_FOUND`，并 SHALL NOT 泄露目标存在性。基准资格成立后，只有授权不依赖目标事实且已成立时，引用目标不存在才 SHALL 返回 `NOT_FOUND`；依赖目标事实的授权按后条处理。同一目标的存在性 SHALL 先于其职位、归属等业务约束；目标存在但约束不满足时返回对应 `VALIDATION_FAILED`。

基准操作资格指职位与权限矩阵允许进入该操作，且不依赖目标记录即可排除 `stp` 或角色硬性禁止。

#### Scenario: 字段格式先于授权
- **WHEN** 无团队创建资格的员工提交缺少所属部门的创建请求
- **THEN** 返回 `VALIDATION_FAILED`（400）并指明缺失字段，不先返回 `FORBIDDEN`

#### Scenario: 基准资格先于引用存在性
- **WHEN** 无部门成员维护资格的用户向一个不存在的部门新增用户—部门关系
- **THEN** 返回 `FORBIDDEN`，不返回 `NOT_FOUND`，也不读取或泄露该部门是否存在

#### Scenario: 无目标依赖授权后的引用校验
- **WHEN** 具备不依赖目标事实的操作授权（如管理员或创始人）创建部门、团队或关系，指定不存在或职位/归属不符的负责人、成员
- **THEN** 目标不存在返回 `NOT_FOUND`，目标存在但业务约束不满足返回 `VALIDATION_FAILED`，均不写入

### Requirement: 目标依赖授权只窄读且不借不存在放行
当授权依赖目标负责人、组织范围或关联事实时，服务端 SHALL 在基准资格成立后只窄读判权所需的最小事实，SHALL NOT 读取无关业务字段。目标不存在时 SHALL NOT 把缺失事实视为满足授权，SHALL NOT 写入；因无法建立授权 SHALL 返回 `FORBIDDEN`。对不具备基准资格的操作者 SHALL 在读取目标前返回 `FORBIDDEN`，SHALL NOT 向其泄露目标存在性。目标存在但负责人或组织范围不满足授权时 SHALL 返回 `FORBIDDEN`。

#### Scenario: 无基准资格不读目标
- **WHEN** 员工向一个不存在的团队新增成员
- **THEN** 返回 `FORBIDDEN`，不读取或泄露该团队是否存在

#### Scenario: 目标依赖授权无法建立
- **WHEN** 已具备基准资格但授权依赖目标负责人事实的操作者（如部门老总或团队长）引用的目标不存在
- **THEN** 返回 `FORBIDDEN`，不写入；缺失负责人事实不得被解释为授权通过

#### Scenario: 目标存在但负责人不符
- **WHEN** 部门老总向非本人负责的部门新增用户—部门关系
- **THEN** 返回 `FORBIDDEN`，不写入，也不以目标不存在替代该结论

### Requirement: 身份校验、权限判定与事务在服务层完成
服务层 SHALL 在门面方法上完成身份校验、资源权限判定与事务边界；控制器 SHALL 只做请求接入与响应组装，SHALL NOT 直接判定资源权限或散列密码；仓储层 SHALL NOT 决定业务权限。密码的统一仓储转换入口、凭据校验与失败合同引用 `backend--user`。

#### Scenario: 控制器不判权限
- **WHEN** 检查任一控制器的实现
- **THEN** 它调用服务层方法，自身不含资源权限分支

#### Scenario: 事务在门面
- **WHEN** 检查一个需要写多表的业务操作
- **THEN** 事务边界标在服务层的公开方法上

#### Scenario: 服务层不重复散列
- **WHEN** 检查服务层的密码处理
- **THEN** 它遵循 `backend--user` 的统一仓储转换入口约定，不自行叠加第二道散列

### Requirement: 不支持的请求媒体类型返回统一失败

当请求的 `Content-Type` 与服务端处理器可消费的媒体类型不匹配时，服务端 SHALL 返回 HTTP 400 的统一失败响应体：`success=false`、`data=null`、`error.code=VALIDATION_FAILED`，并在 `error.fields.contentType` 中给出可读字段错误。响应 MUST NOT 包含异常类名、堆栈、SQL 信息或内部类路径；该请求 MUST NOT 执行业务写入或返回 500。

#### Scenario: 非 JSON 请求体在评论接口被拒绝

- **WHEN** 已认证用户向要求 JSON 请求体的 `POST /api/comments` 发送 `Content-Type: text/plain` 的正文
- **THEN** 返回 HTTP 400 统一响应体，`success=false`、`data=null`、`error.code=VALIDATION_FAILED`、`error.fields.contentType` 存在，不含异常类名、堆栈或 SQL 细节，评论记录数不变

#### Scenario: 全局媒体类型异常处理器返回统一结构

- **WHEN** Web 切片中的 JSON 探针端点 `POST /test/body` 收到 `Content-Type: text/plain` 请求
- **THEN** 返回 HTTP 400、`success=false`、`data=null`、`error.code=VALIDATION_FAILED`、`error.fields.contentType` 存在，响应不包含异常类名、堆栈、SQL 信息或探针敏感常量

## CodeArts 关联

本次判定顺序与基准资格条款尚未单独同步到 CodeArts；以下保留既有追踪链接，新增条款以本规格正文为准。

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 公共能力 | Epic | [71163317 &#91;非功能性需求&#93;公共基础与工程规范](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317) | 业务失败按统一错误族映射、健康检查端点、全局异常处理、分层目录结构、分环境配置、服务层分为门面与模块、目标依赖授权只窄读且不借不存在放行、统一响应体、请求判定按字段格式、基准资格、引用存在性排序、跨领域调用走实现层、身份校验、权限判定与事务在服务层完成、不支持的请求媒体类型返回统一失败 |
| 公共能力 | Feature | [71163320 服务端基础与公共数据约束](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163320) | 业务失败按统一错误族映射、健康检查端点、全局异常处理、分层目录结构、分环境配置、服务层分为门面与模块、目标依赖授权只窄读且不借不存在放行、统一响应体、请求判定按字段格式、基准资格、引用存在性排序、跨领域调用走实现层、身份校验、权限判定与事务在服务层完成、不支持的请求媒体类型返回统一失败 |
| 公共能力 | Story | [71163323 服务端分层与门面模块](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163323) | 分层目录结构、服务层分为门面与模块、跨领域调用走实现层、身份校验、权限判定与事务在服务层完成 |
| 公共能力 | Story | [71163326 统一响应体与集中异常处理](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163326) | 业务失败按统一错误族映射、全局异常处理、统一响应体、不支持的请求媒体类型返回统一失败 |
| 公共能力 | Story | [71163329 健康检查端点与分环境配置](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163329) | 健康检查端点、分环境配置 |
| 公共能力 | Story | [71305948 服务端校验与授权顺序](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71305948) | 请求判定按字段格式、基准资格、引用存在性排序、目标依赖授权只窄读且不借不存在放行 |
