# OpenSpec 规格目录

分类和拆分依据见 [procedure--spec-naming](specs/procedure--spec-naming/spec.md)。门类直接写在 capability 名称中，维持单层规格目录，不另加分类目录。

- 后端：每个已确认实体表或关联表独立成规格；权限、AI、数据公共约束、接口、部署与安全独立。
- 前端：员工端与管理端按页面分别成规格；公共导航、交互和构建独立。
- standard：跨端或与端无关的约束。procedure：人和工具的工作流程。
- 当前 master 尚未建业务表，业务页面多数只有规格；表/页面规格的 Scope 标明事实，不把文档迁移当作实现完成。
- 历史归档保留原样。本次迁移记录见 [reorganize-spec-library](changes/archive/2026-10-09-reorganize-spec-library/proposal.md)，其中 design.md 记录迁移对应关系，tasks.md 记录完成与验证情况。

## 主规格索引

| 规格 | 类型 | 对象或职责 |
|---|---|---|
| [backend--access-control](specs/backend--access-control/spec.md) | 公共能力/规则 | 跨表的权限判定机制：职位层级、权限实体三段语义与权限矩阵 |
| [backend--admin-web-hosting](specs/backend--admin-web-hosting/spec.md) | 公共能力/规则 | 管理端 Web 产物如何从服务端对外提供：`/admins` 下的静态资源、单页应用深层路由的回退，以及与构建基础路径成对的约定 |
| [backend--ai-analysis](specs/backend--ai-analysis/spec.md) | 公共能力/规则 | 跨日志、日志条、任务、用户与报告的 AI 编排机制，保留触发、上下文、输出和失败约束；单表持久化与员工端页面另有独立规格 |
| [backend--ai-report](specs/backend--ai-report/spec.md) | 单表 | AI 分析报告 |
| [backend--api-contract](specs/backend--api-contract/spec.md) | 公共能力/规则 | 接口定义如何只有一份且不漂移：契约由服务端实现派生并随版本库提交，两端据此生成客户端而不手写，导出与生成的链路本身由持续集成把关 |
| [backend--containerized-deployment](specs/backend--containerized-deployment/spec.md) | 公共能力/规则 | 服务端的部署形态：单一容器同时承载接口与管理端产物、镜像不含构建工具链、配置经环境变量注入、内存受限运行、数据库不对公网暴露、数据持久化，以及容器的健康检查 |
| [backend--data-access](specs/backend--data-access/spec.md) | 公共能力/规则 | 服务端与数据库之间的那层规矩：连接池按环境区分，数据形状按其变更原因分处 `schema/`（实体）与 `requests/`（通讯形状），表结构只由版本化迁移脚本演进 —— 应用启动时不建表、不改表 |
| [backend--data-model-common](specs/backend--data-model-common/spec.md) | 公共能力/规则 | 全体实体共同适用的逻辑删除与多公司预留约束 |
| [backend--department](specs/backend--department/spec.md) | 单表 | 部门 |
| [backend--journal](specs/backend--journal/spec.md) | 单表 | 个人日志 |
| [backend--journal-piece](specs/backend--journal-piece/spec.md) | 单表 | 日志条 |
| [backend--position-permission](specs/backend--position-permission/spec.md) | 单表 | 职位—权限实体关联 |
| [backend--server-foundation](specs/backend--server-foundation/spec.md) | 公共能力/规则 | 服务端的地基：分层的目录结构与各层职责、所有业务接口共用的统一响应体、集中且不泄露内部信息的异常处理、健康检查端点，以及按环境分离的配置 |
| [backend--task](specs/backend--task/spec.md) | 单表 | 任务 |
| [backend--task-user](specs/backend--task-user/spec.md) | 单表 | 任务—用户关联 |
| [backend--team](specs/backend--team/spec.md) | 单表 | 团队 |
| [backend--transport-security](specs/backend--transport-security/spec.md) | 公共能力/规则 | 对外流量的加密：以 TLS 提供服务并拒绝明文、证书自签名且 SAN 含实际访问地址、证书与口令经挂载与环境变量注入而不进镜像，未注入时行为与引入本能力前一致 |
| [backend--user](specs/backend--user/spec.md) | 单表 | 用户 |
| [backend--user-department](specs/backend--user-department/spec.md) | 单表 | 用户—部门关联 |
| [backend--user-team](specs/backend--user-team/spec.md) | 单表 | 用户—团队关联 |
| [frontend--admin-home](specs/frontend--admin-home/spec.md) | 页面 | 管理端首页 |
| [frontend--admin-organization](specs/frontend--admin-organization/spec.md) | 页面 | 管理端组织架构页 |
| [frontend--admin-personnel](specs/frontend--admin-personnel/spec.md) | 页面 | 管理端人员管理页 |
| [frontend--admin-shell](specs/frontend--admin-shell/spec.md) | 公共能力/规则 | 管理端跨页面共用的左侧导航和右侧工作区，导航按业务闭环组织 |
| [frontend--admin-system](specs/frontend--admin-system/spec.md) | 页面 | 管理端系统信息页 |
| [frontend--admin-task](specs/frontend--admin-task/spec.md) | 页面 | 管理端任务管理页 |
| [frontend--client-entrypoints](specs/frontend--client-entrypoints/spec.md) | 公共能力/规则 | Flutter 工程里两个入口如何并存：两个入口文件与各自产物彼此独立，共享目录只放与业务领域无关的通用能力，两端共用的界面元素只实现一份 |
| [frontend--design-language](specs/frontend--design-language/spec.md) | 公共能力/规则 | 员工端跨页面共用的呈现与交互约定 |
| [frontend--field-ai](specs/frontend--field-ai/spec.md) | 页面 | 员工端 AI 分析页 |
| [frontend--field-calendar](specs/frontend--field-calendar/spec.md) | 页面 | 员工端视图页（月、日为同一页面的子视图） |
| [frontend--field-home](specs/frontend--field-home/spec.md) | 页面 | 员工端首页 |
| [frontend--field-journal](specs/frontend--field-journal/spec.md) | 页面 | 员工端日志页 |
| [frontend--field-navigation](specs/frontend--field-navigation/spec.md) | 公共能力/规则 | 员工端共用导航与日志/任务页间翻转规则，包含五个顶层入口以及主页到完整内容的导航；本规格是跨页面能力，不是页面集合 |
| [frontend--field-profile](specs/frontend--field-profile/spec.md) | 页面 | 员工端我的页 |
| [frontend--field-task](specs/frontend--field-task/spec.md) | 页面 | 员工端任务页 |
| [standard--self-contained-build](specs/standard--self-contained-build/spec.md) | 公共能力/规则 | 产物必须在无外网的内网里可用这一条架构约束：运行时不向任何外部域名发起请求，渲染引擎与中文字体随产物一同分发，且这些构建参数由持续集成守住 |
| [procedure--ci-pipeline](specs/procedure--ci-pipeline/spec.md) | 公共能力/规则 | 流水线怎么跑：编译在流水线完成而部署目标不承担编译、客户端产物先于服务端打包、镜像在部署目标构建、凭据不落版本库，以及任一阶段失败即阻断后续 |
| [procedure--prototype-workflow](specs/procedure--prototype-workflow/spec.md) | 公共能力/规则 | 原型这一整套做法本身：规格与未决问题只留在 master、代码单向流向原型分支、原型按正式内容构建并连真实后端，不审不查的豁免只到原型为止，以及它在未决问题清零后如何结束 |
| [procedure--spec-naming](specs/procedure--spec-naming/spec.md) | 公共能力/规则 | 规格库自身的命名、分类与迁移规则：四类门类前缀、后端一表一规格、前端一页一规格、公共能力独立、只依已确认内容划分，以及迁移记录与历史归档的要求 |
| [standard--code-style](specs/standard--code-style/spec.md) | 公共能力/规则 | 代码与提交的书写规范：提交信息怎么写、由什么来保证它被遵守，以及脚本入库时的换行与执行位 |
| [standard--repo-layout](specs/standard--repo-layout/spec.md) | 公共能力/规则 | 仓库自身的形状：顶层只留三个目录、客户端工程同时承载两端、忽略规则覆盖三套工具链 |
| [standard--scope-boundaries](specs/standard--scope-boundaries/spec.md) | 公共能力/规则 | 系统做什么、不做什么：以汇总展示既有信息为主、只服务内部人员、不做审批流转与地图，排期只呈现；并定下单公司前提下预留多公司余地、权限按职位角色判定这两条边界 |
