# standard--codearts-traceability Specification

## Purpose

规定业务模块、技术标准与页面主规格同 CodeArts 需求管理的双向关联格式，使表模块、页面行为和 Epic、Feature、Story 的覆盖范围可追溯。保留后端按表、前端按页面的规格粒度，并明确尚未录入和后续维护的处理方式。

## Requirements

### Requirement: 主规格末尾统一记录 CodeArts 关联

纳入 CodeArts 需求管理的 `backend--` 与 `frontend--` 主规格 SHALL 在文件末尾设置 `## CodeArts 关联`，记录项目名称、项目 ID，以及列为「模块」「层级」「CodeArts 链接」「本 SPEC 覆盖范围」的关联表。每行 SHALL 表示一个实际关联的 Epic、Feature 或 Story；覆盖范围 SHALL 指向本规格的 Requirement 名称或明确的页面行为，不以项目首页代替需求项链接。

#### Scenario: 记录已录入的表模块
- **WHEN** 用户表规格对应的模块 Epic 和人员录入 Story 已建立
- **THEN** 末尾关联区记录项目身份与这两个需求项的详情链接，并分别说明模块范围和人员录入要求

#### Scenario: 使用统一表头
- **WHEN** 编写关联区
- **THEN** 使用以下格式，尖括号仅表示模板占位，实际关联区填写真实值

```markdown
## CodeArts 关联

项目：<项目名称>（<项目 ID>）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| <模块名称> | <Epic / Feature / Story> | [<需求项 ID 与标题>](<真实详情 URL>) | <Requirement 名称或页面行为> |
```

### Requirement: 需求关联保留表模块与页面边界

业务需求 SHALL 以数据表及其关联逻辑为模块，模块对应 Epic，Feature 与 Story 按业务能力和可验收行为细分；SHALL NOT 为补齐层级把每个字段机械拆成 Story。后端业务规格 SHALL 关联所属表模块；前端业务规格 SHALL 保留一页一规格，可关联多个模块的需求项。同一 Story SHALL 有一个主要归属模块，跨模块协作 SHALL 通过覆盖范围和依赖引用表达，SHALL NOT 为每份 SPEC 重复创建相同需求项。

#### Scenario: 首页涉及多个表模块
- **WHEN** 员工首页展示目标、关联任务和日志
- **THEN** 首页规格仍为一份，在关联区分别引用目标、任务关联和日志模块的相关需求项，并标明各项覆盖的页面行为

#### Scenario: 一项需求覆盖前后端
- **WHEN** 日志当天重写 Story 同时涉及日志表合同与日志页面交互
- **THEN** 两份规格引用同一个日志模块 Story，各自说明所覆盖的服务端约束或页面行为

### Requirement: 公共能力按实际职责关联

服务端技术标准、跨页面公共界面等非业务规格 SHALL 按实际职责关联公共模块或相关业务需求。`backend--` 承载业务表模块，`standard--backend-` 承载后端公共技术约束；SHALL NOT 仅凭门类改变已有需求项的模块或父级。条款归并或改名 SHALL 同步当前来源映射并保留真实工作项 ID；同一目标规格中的同一工作项只保留一行，覆盖范围按条款合并。`standard--` 与 `procedure--` 规格 SHALL 仅在纳入需求管理范围时设置关联区。历史归档和固定提交上的反链 SHALL NOT 为迁移而追改。

#### Scenario: 关联接口契约公共能力
- **WHEN** 将接口契约规格纳入 CodeArts 管理
- **THEN** 关联承载该公共能力的需求项，保留原规格职责，不虚构接口契约业务表

### Requirement: 未录入内容明确保留待办状态

尚未建立需求项的规格 SHALL 在关联区标明「尚未录入」及待录入范围；部分录入时 SHALL 仅列出已存在的关联，并说明未覆盖部分。关联区 SHALL NOT 使用虚构 ID、猜测 URL 或模板占位冒充有效关联。已列入 `QUESTIONS.md` 的未决内容 SHALL 引用原问题，SHALL NOT 为完成关联擅自确定业务取值或验收结论。存量规格 SHALL 随需求录入逐批补齐关联区。

#### Scenario: 模块已建立但 Story 尚未建立
- **WHEN** 已存在模块 Epic，而详细行为尚未录入
- **THEN** 只链接真实 Epic，并标明哪些行为尚未录入，不声称 Story 覆盖已完成

#### Scenario: 统计口径未确定
- **WHEN** 展示要求已录入，但统计口径仍有未决问题
- **THEN** 保留展示需求的真实链接，引用对应问题并标明口径待确认，不填入推测公式

### Requirement: 链接直接定位真实需求项

CodeArts 关联 SHALL 使用实际需求项详情页的稳定链接，并记录可核对的需求项 ID 与标题；链接 SHALL 定位到所记项目的对应需求项。访问需要正常账号登录不影响关联有效性。链接 SHALL NOT 包含 AK、SK、访问令牌或临时认证票据；SHALL NOT 使用依赖临时授权的 URL 作为持久关联。

#### Scenario: 复制实际详情链接
- **WHEN** 添加一个 Story 的关联
- **THEN** 复制其实际详情页链接，核对项目与 ID，并用 ID 和标题作为链接文字

### Requirement: 需求项反向引用规格并同步维护

关联的 CodeArts 需求项 SHALL 在描述或关联资料中反向引用仓库主规格路径及其覆盖的 Requirement 或页面行为；可用时 SHALL 提供可点击的仓库链接。业务合同 SHALL 由 OpenSpec 主规格维护，CodeArts SHALL 承载需求规划、跟踪与验收，SHALL NOT 用外部链接替代规格正文。规格改名、覆盖范围改变或需求项替换时 SHALL 更新双向关联；既有正确需求项 SHALL 复用。

#### Scenario: 规格路径调整
- **WHEN** 主规格改名而需求项继续有效
- **THEN** 更新 CodeArts 中的规格引用，保留有效需求项链接，并核对覆盖范围

#### Scenario: 需求项合并
- **WHEN** 原 Story 被合并到另一个有效 Story
- **THEN** 主规格关联更新为承接需求的 Story，反向引用对应规格与行为，保留 CodeArts 中的历史追溯

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 公共能力 | Epic | [71163317 &#91;非功能性需求&#93;公共基础与工程规范](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317) | 主规格末尾统一记录 CodeArts 关联、公共能力按实际职责关联、未录入内容明确保留待办状态、链接直接定位真实需求项、需求关联保留表模块与页面边界、需求项反向引用规格并同步维护 |
| 公共能力 | Feature | [71163446 提交、规格与仓库规范](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163446) | 主规格末尾统一记录 CodeArts 关联、公共能力按实际职责关联、未录入内容明确保留待办状态、链接直接定位真实需求项、需求关联保留表模块与页面边界、需求项反向引用规格并同步维护 |
| 公共能力 | Story | [71163450 CodeArts 关联格式与真实链接](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163450) | 主规格末尾统一记录 CodeArts 关联、链接直接定位真实需求项、需求项反向引用规格并同步维护 |
| 公共能力 | Story | [71163451 需求归属与未录入状态](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163451) | 公共能力按实际职责关联、未录入内容明确保留待办状态、需求关联保留表模块与页面边界 |
