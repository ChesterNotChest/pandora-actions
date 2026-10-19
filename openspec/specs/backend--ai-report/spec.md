# backend--ai-report Specification

## Purpose

定义 AI 分析报告这一张实体表的标识、内容与持有者，以用户和日期确定报告唯一粒度，并规定生成画像与建议所需的输入。报告内容是一次完整 JSON，键固定为 `portrait`（个人画像）、`recentAdvice`（近期建议）、`careerAdvice`（职业规划建议）三个非空字符串字段，按要点组织且有长度上界；报告只依据该用户已保存的逐日日志原文与其个人上下文生成，生成主体是系统，模型失败不写入、不用旧报告顶替。本模块承载报告生成的触发、前置合同、模型输出合同与失败约束；日志原文保存和页面呈现由相应模块负责。

## Requirements

### Requirement: AI 分析报告记录内容与持有者
系统 SHALL 持久化 AI 分析报告，每条报告 SHALL 记录报告 id、报告内容、报告持有者 id 和日期。报告持有者 id SHALL 对应被分析的用户。

#### Scenario: 报告归属可识别
- **WHEN** 读取一条 AI 分析报告
- **THEN** 能确定报告标识、内容、被分析用户与报告日期

### Requirement: AI 分析报告以用户加日期为粒度
系统 SHALL 持久化 AI 分析报告，一条报告 SHALL 记录其内容与持有者，并 SHALL 以「用户 + 日期」为唯一维度。

#### Scenario: 每人每天一份
- **WHEN** 同一天内对同一用户重复开展分析
- **THEN** 只存在一份报告，后续分析编辑该份

#### Scenario: 当天首次分析
- **WHEN** 当天尚无该用户的分析报告
- **THEN** 新建一份

#### Scenario: 当天再次分析
- **WHEN** 当天已有该用户的分析报告
- **THEN** 编辑已有那一份，不新建第二份

### Requirement: 分析结果的可见范围由权限矩阵决定
分析结果 SHALL 归属于其对应的用户。其可见范围 SHALL 由权限矩阵判定，SHALL NOT 默认只有本人可见。

#### Scenario: 本人可见
- **WHEN** 用户查看分析结果
- **THEN** 能看到属于自己的分析结果

#### Scenario: 依矩阵放行
- **WHEN** 一名用户查看另一名用户的分析结果
- **THEN** 系统依权限矩阵判定，而不是一律拒绝

#### Scenario: 上级不因上下级关系自动可见
- **WHEN** 一名老总查看其下级的分析结果
- **THEN** 依矩阵取值为「自己」，故不放行

### Requirement: 由日志与个人信息生成画像与建议
系统 SHALL 基于该用户已保存的逐日日志原文，结合该用户的个人信息，生成用户画像，并给出近期建议与职业规划建议。个人信息 SHALL 至少包含年龄、职位与 MBTI，作为上下文提供给模型。

报告输入 SHALL 是逐日日志原文本身，SHALL NOT 以日志条、AI 拆解结果或职称、晋升通道之类信息替代；报告生成 SHALL NOT 修改、回写或删除日志原文。

#### Scenario: 生成画像与建议
- **WHEN** 用户已积累日志原文并开展分析
- **THEN** 系统生成该用户的画像、近期建议与职业规划建议，供 AI 分析页面呈现

#### Scenario: MBTI 作为上下文
- **WHEN** 生成画像
- **THEN** MBTI 与年龄、职位一并作为上下文提供

#### Scenario: 只依据日志原文
- **WHEN** 启动一次报告生成
- **THEN** 输入为该用户已保存的逐日日志原文与个人上下文，不使用日志条、拆解结果或职称、晋升通道类信息，且原文在生成前后逐字不变

#### Scenario: 建议随近期数据调整
- **WHEN** 用户改写近期日志原文后再次生成报告
- **THEN** 报告内容反映改写后的原文，而不是固定不变

### Requirement: 触发时机为日志变动之后
日志原文成功保存后，系统 SHALL 自动触发报告生成，SHALL NOT 要求用户另行发起分析请求。生成调用主体 SHALL 为系统而非日志提交者；用户直接增改报告仍受 `backend--role-permission` 的拦截配置约束。

#### Scenario: 新增日志
- **WHEN** 用户新建一条日志
- **THEN** 系统自动开展后续流程，用户无需再单独触发

#### Scenario: 编辑日志
- **WHEN** 用户按 `backend--journal` 改写当天已有日志
- **THEN** 系统自动重新开展后续流程

### Requirement: 报告生成读取已保存的日志原文
报告模块 SHALL 接收被分析用户、报告日期与已保存的日志原文，结合用户模块提供的个人信息生成报告。保存时序、保存失败不触发、报告失败不回滚以及分别反馈的判据 SHALL 遵循 `backend--journal` 的「日志原文保存独立于报告生成」；报告模块只消费该合同提供的已保存输入。

被分析用户在该报告日期没有已保存的日志原文时，报告模块 SHALL NOT 调用模型凭空生成报告，SHALL 按无报告如实呈现。

#### Scenario: 原文保存先于模型调用
- **WHEN** 用户按 `backend--journal` 新建或当天改写日志并成功保存
- **THEN** 系统以保存后的原文作为报告输入

#### Scenario: 模型失败保留原文
- **WHEN** 外部模型超时、不可用或返回不合格 JSON
- **THEN** 报告生成明确失败，用户保存的日志原文及编辑内容仍可查询，不随报告写入回滚

#### Scenario: 无原文不生成
- **WHEN** 被分析用户在报告日期没有已保存的日志原文
- **THEN** 不调用模型、不生成报告，读取时如实呈现「没有报告」，不产出默认画像或建议

#### Scenario: 持有者来自被分析用户
- **WHEN** 系统针对某名用户的日志开展分析
- **THEN** 报告持有者为该被分析用户，不因生成调用主体为系统而改变归属

### Requirement: 模型输出为一次性 JSON，键为固定集合
大模型的返回 SHALL 是一次性的 JSON，SHALL NOT 采用长链多工具逐个调用的形式 —— 后者涉及上下文管理，复杂度不成比例。

报告 JSON 的顶层 SHALL 是一个对象；同一对象内 SHALL NOT 出现重复键名，出现重复键即判为不合格。报告 JSON SHALL 恰好包含下表三个键；三者均为必需，取值 SHALL 为非空字符串；除下表外 SHALL NOT 出现其他键，键名 SHALL 逐字一致。

| 键 | 板块 | 类型 |
|---|---|---|
| `portrait` | 个人画像 | 字符串 |
| `recentAdvice` | 近期建议 | 字符串 |
| `careerAdvice` | 职业规划建议 | 字符串 |

每个键的取值 SHALL 是按要点组织的纯文本：1 至 6 条要点，每条独占一行并以 `- ` 开头，条目内不换行；SHALL NOT 使用 Markdown 标题、代码块或表格。单条要点 SHALL NOT 超过 80 个字符，单个字段取值 SHALL NOT 超过 500 个字符（均按 Unicode 码点计）。

#### Scenario: 键在固定集合内
- **WHEN** 检查模型返回的 JSON
- **THEN** 其顶层恰好是 `portrait`、`recentAdvice`、`careerAdvice` 三个键，既不出现集合之外的键，也不缺键

#### Scenario: 单次返回
- **WHEN** 系统请求模型
- **THEN** 一次请求得到一个完整 JSON，而不是多轮工具调用来回拼装

#### Scenario: 模式在调用前按供应商能力确认
- **WHEN** 系统准备调用外部模型服务
- **THEN** 请求模式（JSON Schema 模式或 JSON Object 模式）在调用前按已确认的供应商与模型能力一次性确定，SHALL NOT 在请求失败时于运行中改换模式或替换模型

#### Scenario: 模式不改变判据
- **WHEN** 采用任一已确认的请求模式
- **THEN** 服务端在写入前以同一套判据（键集合、类型、非空、要点结构、长度）校验；各平台对 schema 关键字的支持范围不同，要点结构与长度上限在提示词中逐字给出并统一由服务端校验

#### Scenario: 内容紧扣原文
- **WHEN** 检查任一字段的取值
- **THEN** 内容紧扣该用户已保存的日志原文与个人上下文，不写成放之四海而皆准的套话，不重复解释同一要点

#### Scenario: 空值与越界判不合格
- **WHEN** 任一键缺失、为 `null`、为空串或仅含空白，或取值不满足要点条数、条目格式或长度上限
- **THEN** 该次输出判为不合格，按「不合格输出不写入」处理，不写入部分结果

#### Scenario: 判据不变的重采样
- **WHEN** 首轮返回未通过上述判据
- **THEN** 允许在判据一字不放宽的前提下重新请求至多一次；两轮均不合格即本次生成失败，不修补内容、不用旧报告顶替

### Requirement: 分析由外部大模型服务完成
系统 SHALL 通过外部大模型服务完成日志内容的分析。

#### Scenario: 分析调用外部服务
- **WHEN** 系统开展分析
- **THEN** 分析由外部大模型服务产出，而不是由本地规则或统计逻辑模拟

### Requirement: 不降级，禁止旁路
外部分析服务不可用时，系统 SHALL 抛出异常，SHALL NOT 提供降级结果。

系统 SHALL NOT 构建任何旁路，SHALL NOT 以模式匹配、规则模拟或本地兜底替代模型输出。

> 需求方对这条的措辞是「坚定不移地禁止构建旁路」。这是硬约束：宁可失败，也不要一个看起来能用、实际不是模型产出的结果。

#### Scenario: 服务不可用
- **WHEN** 外部大模型服务不可用
- **THEN** 系统抛异常，不返回替代结果

#### Scenario: 不存在模拟实现
- **WHEN** 审查分析相关的实现
- **THEN** 不存在规则匹配、模板拼装或本地兜底一类的旁路

### Requirement: 报告内容经校验后整体写入
报告模块 SHALL 以一次完整 JSON 产出报告内容，并以弱 Agent 式工具调用完成新建或更新。只有模型调用成功且输出符合固定键合同时 SHALL 写入报告，SHALL NOT 写入部分结果或替代内容。持久化 SHALL 保证同一用户同一日期最多一份报告，更新时 SHALL 保持已有报告的标识和持有者。

写入的报告内容 SHALL 就是上述三个键构成的 JSON，读取时三个键各自还原为一个板块的内容；写入 SHALL NOT 新增、补齐或改写模型未返回的键与取值。

#### Scenario: 不合格输出不写入
- **WHEN** 模型输出无法解析为 JSON、包含固定集合之外的键，或为缺失、`null`、空串等不合格取值
- **THEN** 该次报告生成失败，不将不合格内容作为报告保存

#### Scenario: 写入内容还原三板块
- **WHEN** 报告写入成功后读取该报告
- **THEN** `portrait`、`recentAdvice`、`careerAdvice` 三个键各自对应一个板块的内容，不出现第四个键，也不补齐模型未返回的取值

#### Scenario: 当天更新保留身份
- **WHEN** 同一用户当天已有报告且本次产生合格的新内容
- **THEN** 更新已有报告内容，其报告 id、持有者和日期不变

#### Scenario: 并发分析保持人日唯一
- **WHEN** 同一用户同一日期的分析并发完成
- **THEN** 存储中仍最多一份报告，不产生重复人日报告

### Requirement: 报告读取显式区分缺席与失败
报告模块 SHALL 按持有者和日期查询报告，并依据 `backend--role-permission` 中 `airp` 资源的 `view` 配置判定访问。无记录、访问被拦截和报告生成失败 SHALL 保持可区分，SHALL NOT 以虚构报告代替这些结果。

读取结果 SHALL 包含报告日期这一生成时事实，报告日期 SHALL 是最近一次成功生成所归属的业务日期。同一天已存在旧报告而最近一次生成失败时，读取结果 SHALL 能区分「存在既有报告」与「本次生成失败」，SHALL NOT 把旧报告标成本次生成的结果。

最近一次生成尝试的状态 SHALL 持久化，并至少区分生成中、成功、失败与无原文未生成；服务重启或请求由另一服务实例处理后 SHALL 仍可读取。尝试状态 SHALL 与成功报告内容分开保存，使失败状态不覆盖旧成功报告。每次尝试 SHALL 带有不可复用的尝试标识，完成写入只允许更新同一标识仍为当前尝试的记录；较早尝试晚到 SHALL NOT 覆盖后来开始的尝试状态。失败原因只保存可对外呈现的摘要，SHALL NOT 保存异常堆栈、模型原始输出或凭据。

#### Scenario: 当天没有报告
- **WHEN** 查询指定用户指定日期的报告且没有记录
- **THEN** 如实返回无报告状态，不生成默认画像或建议

#### Scenario: 访问被拦截
- **WHEN** 权限配置不允许操作者读取目标用户的报告
- **THEN** 返回访问失败，不返回目标报告内容

#### Scenario: 既有报告带生成日期
- **WHEN** 读取一份既有报告
- **THEN** 一并得到其内容与报告日期，报告日期可用于注明该内容对应的生成时事实

#### Scenario: 生成失败不顶替
- **WHEN** 同一天已存在旧报告而本次生成失败
- **THEN** 如实呈现本次生成失败；旧报告仍按其自身报告日期可读，不被标为本次结果

#### Scenario: 重启与多实例仍能读取失败
- **WHEN** 最近一次生成失败后服务重启，或读取请求到达另一服务实例
- **THEN** 仍能读取该次失败状态，旧成功报告内容保持可读

#### Scenario: 较早尝试晚到不覆盖较新状态
- **WHEN** 两次生成先后开始，较早的一次在较新一次成功后才返回失败
- **THEN** 最近尝试仍为较新一次成功，不被较早失败覆盖

### Requirement: 报告更新只采用当前已保存原文
同一人同一天多次改写日志时，报告生成 SHALL 对应已保存的输入版本；提交报告前 SHALL 核验该输入仍是当前日志原文。已过时的生成结果 SHALL NOT 覆盖新原文对应的报告或修改日志，SHALL 明确区分过时结果与成功更新。每份成功报告 SHALL 保存被分析原文的 SHA-256 摘要 `source_digest`；原文核验与报告写入 SHALL 在同一条数据库语句中完成，不依赖进程内锁、服务端时钟或单实例顺序。

#### Scenario: 较早分析晚到
- **WHEN** 当天日志先保存甲再保存乙，针对甲的模型调用在乙之后返回
- **THEN** 甲的过时结果不写为当前报告，乙原文保持不变；后续按乙的已保存原文生成报告

### Requirement: 报告生成与读取异常按统一错误族映射
报告模块 SHALL 把本表可预期的失败映射到 `standard--backend-server-foundation` 的稳定错误码；权限不足 SHALL 被拒绝且不通过错误细节枚举无权报告。「无报告」是成功的缺席状态，SHALL NOT 用 `NOT_FOUND` 或虚构报告代替。

#### Scenario: 报告失败按操作条件映射
- **WHEN** 报告读取或生成出现下表所列失败
- **THEN** 返回对应稳定 code 和 HTTP 状态，并保持所列数据效果

| code | HTTP | 触发条件 | 结果约束 |
|---|---|---|---|
| `VALIDATION_FAILED` | 400 | 报告持有者或报告日期等读取参数缺失或非法 | 指明失败字段，不返回报告内容 |
| `NOT_FOUND` | 404 | 读取报告的持有者用户不存在（不同于「无报告」缺席） | 不暴露内部细节；与缺席状态相区分 |
| `FORBIDDEN` | 403 | 按 `airp` 的 `view` 配置拦截的读取 | 返回访问失败，不返回报告内容，文案不枚举无权报告 |
| `AI_UPSTREAM_FAILED` | 502 | 外部大模型超时、不可用；模型返回无法解析或不符合固定键合同的内容 | 标明 AI 上游失败，不伪装成校验失败或对象不存在；不合格输出不部分持久化，日志原文不受影响 |
| `STATE_CONFLICT` | 409 | 过时的生成结果对应的写入与已保存原文版本冲突 | 区分过时结果与成功更新，不用旧结果覆盖新原文对应的报告 |
| `INTERNAL_ERROR` | 500 | 报告持久化或事务提交失败 | 不返回堆栈或异常类名；不遗留部分报告，已保存的日志原文保持可查询且不回滚 |

#### Scenario: 不合格 JSON 不部分持久化
- **WHEN** 模型返回缺键、`null`、空串或超出固定集合的内容
- **THEN** 按 `AI_UPSTREAM_FAILED` 失败返回，存储中不写入部分结果，也不保留不合格报告

#### Scenario: 模型不可用不降级
- **WHEN** 外部大模型服务超时或不可用
- **THEN** 返回 `AI_UPSTREAM_FAILED`，不返回本地兜底或旧报告顶替

#### Scenario: 报告持久化失败保留原文
- **WHEN** 模型输出合格但报告写入或事务提交失败
- **THEN** 返回 `INTERNAL_ERROR`，不遗留部分报告，已保存的日志原文保持可查询

#### Scenario: 无报告不是 404
- **WHEN** 查询的持有者存在但该日期没有报告
- **THEN** 返回成功的缺席状态，而不是 `NOT_FOUND`，也不生成默认画像

#### Scenario: 访问被拦截与生成失败可区分
- **WHEN** 权限拦截一次读取，而同一用户当天另有一次生成失败
- **THEN** 分别得到 `FORBIDDEN` 与 `AI_UPSTREAM_FAILED`，且均与「无报告」缺席相区分

## 边界与依赖

`backend--journal` 提供已经保存的逐日日志原文，报告模块结合用户个人上下文完成分析；页面呈现仍见 `frontend--field-ai`。原文保存与报告生成的事务边界独立，保留原文属于输入持久化，不属于模型输出的降级或旁路；报告生成 SHALL NOT 改动日志原文。

外部模型服务的端点、凭据与模型名属部署期环境配置，按既有运行时环境变量与凭据保护准则提供，本 SPEC 不规定其取值；未配置或不可用时按「不降级，禁止旁路」如实失败。该调用是本项目唯一被允许的对外网络集成，其与自包含构建约束的关系见 `standard--self-contained-build`。

报告 JSON 的键集合、类型、非空与要点结构、长度判据已在本 SPEC 固定，不再留有未决项；报告写入遵循 `standard--backend-data-model-common` 的全局逻辑删除约定。

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| AI分析报告 | Epic | [71163458 AI 分析报告](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163458) | AI 分析报告记录内容与持有者、AI 分析报告以用户加日期为粒度、分析结果的可见范围由权限矩阵决定、由日志与个人信息生成画像与建议、触发时机为日志变动之后、报告生成读取已保存的日志原文、模型输出为一次性 JSON，键为固定集合、分析由外部大模型服务完成、不降级，禁止旁路、报告内容经校验后整体写入、报告读取显式区分缺席与失败、报告更新只采用当前已保存原文（AI分析报告 段） |
| AI分析报告 | Feature | [71163463 报告存储与每日唯一性](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163463) | AI 分析报告记录内容与持有者、AI 分析报告以用户加日期为粒度、报告内容经校验后整体写入 |
| AI分析报告 | Story | [71163467 报告记录、人日唯一粒度与经校验整体写入](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163467) | AI 分析报告记录内容与持有者、AI 分析报告以用户加日期为粒度、报告内容经校验后整体写入 |
| AI分析报告 | Feature | [71163471 系统触发与输入上下文](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163471) | 由日志与个人信息生成画像与建议、触发时机为日志变动之后、报告生成读取已保存的日志原文 |
| AI分析报告 | Story | [71163476 日志原文保存后由系统自动触发分析](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163476) | 触发时机为日志变动之后 |
| AI分析报告 | Story | [71163480 只读已保存原文生成报告，失败不回滚原文](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163480) | 报告生成读取已保存的日志原文 |
| AI分析报告 | Story | [71163482 生成并分板块呈现画像、近期建议与职业规划建议](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163482) | 由日志与个人信息生成画像与建议 |
| AI分析报告 | Feature | [71163486 模型输出校验与失败处理](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163486) | 模型输出为一次性 JSON，键为固定集合、分析由外部大模型服务完成、不降级，禁止旁路、报告更新只采用当前已保存原文 |
| AI分析报告 | Story | [71163492 校验报告 JSON 的固定三字段输出](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163492) | 模型输出为一次性 JSON，键为固定集合 |
| AI分析报告 | Story | [71163495 外部分析服务且不降级、禁止旁路](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163495) | 分析由外部大模型服务完成、不降级，禁止旁路 |
| AI分析报告 | Story | [71163500 过时生成结果不覆盖新原文对应的报告](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163500) | 报告更新只采用当前已保存原文 |
| AI分析报告 | Feature | [71163503 报告读取与可见范围](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163503) | 分析结果的可见范围由权限矩阵决定、报告读取显式区分缺席与失败 |
| AI分析报告 | Story | [71163505 按权限读取报告并区分无报告与失败](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163505) | 分析结果的可见范围由权限矩阵决定、报告读取显式区分缺席与失败 |
| 公共能力 | Epic | [71163317 公共基础与工程规范](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317) | 报告生成与读取异常按统一错误族映射（公共能力 段） |
| 公共能力 | Feature | [71163320 服务端基础与公共数据约束](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163320) | 报告生成与读取异常按统一错误族映射 |
| 公共能力 | Story | [71163326 统一响应体与集中异常处理](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163326) | 报告生成与读取异常按统一错误族映射 |
