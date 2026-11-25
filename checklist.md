- [ X ] backend--admin-audit-log/spec.md
  差异：动作覆盖及任务偏好场景仍列独立任务删除/终止，与 backend--task 的独立删除退役、申请验收状态机不一致；成员审计场景仍使用停用关系恢复，尚未区分已退役的人员归属表与保留的业务关联。
  解决策略：① 推荐：按现行任务状态机及单值组织命令更新动作、输入和审计效果，删除独立任务删除及旧归属关系恢复描述；② 保留历史动作码供历史记录查询，将其与当前可调用动作明确分列。
- [ X ] backend--ai-report/spec.md
  差异：边界仍称模型调用是唯一对外网络集成，与 backend--holiday-calendar 的后台双来源获取冲突；生成租约预算只计一次模型调用超时，而同规格允许首轮不合格后再请求一次，未覆盖这条执行路径的排队及执行预算。
  解决策略：① 推荐：引用自包含构建规格的两类网络集成边界，并按允许的两次调用计算完整队列租约预算；② 保留当前租约长度，但单独确定覆盖重采样的总执行时限，校验其与排队预算相容。
- [ X ] backend--comment/spec.md
  差异：不可删除合同与 backend--journal“日志附属写入与评论边界”及“历史日志评论”中允许删除本人评论的描述冲突。
  解决策略：① 推荐：清除日志规格中允许删除本人评论的残留，统一为读取与发表；② 日志规格不再重复列评论动作，只引用本规格的不可删除合同。
- [ X ] backend--daily-item/spec.md
- [   ] backend--department/spec.md
- [ X ] backend--goal/spec.md
  差异：状态仅定义进行中/已归档及通用状态修改，未明确拒绝已归档转回进行中的直接请求，而 frontend--admin-goal-archive“ 不绕过两态约束”要求该请求被拒绝。
  解决策略：① 推荐：在目标状态转换合同中明确已归档不可恢复，补齐直接请求的拒绝场景；② 将页面的禁止恢复限定为页面能力，后端恢复是否允许作为待确认决策保留，不自行放行。
- [ X ] backend--holiday-calendar/spec.md
- [ X ] backend--journal/spec.md
  差异：“日志附属写入与评论边界”及其历史日志场景允许删除本人评论，与 backend--comment 的所有评论不可删除冲突；backend--role-permission 仍以当天/业务日期限制引用日志写入，未统一为建后 24 小时。
  解决策略：① 推荐：评论动作统一为读取/发表，权限规格引用创建窗口及建后 24 小时编辑窗口；② 删除两处重复规则，分别引用评论规格和本规格的窗口条款。
- [   ] backend--notification/spec.md
- [ X ] backend--role-permission/spec.md
  差异：“任务关联参与本人判定”场景仍以普通关联满足 slf、以历史创建人满足 crt，与当前负责人唯一维护主体及本规格 crt 新定义相反；日志写入仍引用当天限制；Web 全职位登录与此前仅管理员 Web 准入口径不一致。
  解决策略：① 推荐：任务场景改为仅当前负责人满足维护资格，日志引用建后 24 小时窗口；Web 条款按已确认的管理员准入口径统一；② 任务和日志不重复展开资格，引用所属业务规格，Web 如有更新决定先核对其明确来源再同步全部登录条款。
- [ X ] backend--tag/spec.md
- [ X ] backend--tag-target/spec.md
- [   ] backend--task/spec.md
- [ X ] backend--task-history/spec.md
  差异：“恢复不覆盖归属与状态”场景允许非法字段“整单不采用”，而要求正文及 backend--task 的只读字段合同要求整单拒绝，输入结果不唯一。
  解决策略：① 推荐：统一为携带只读归属/状态字段整单返回 VALIDATION_FAILED，无字段被保存；② 场景仅引用任务写请求的只读字段拒绝合同，不保留静默忽略选项。
- [   ] backend--task-user/spec.md
- [   ] backend--team/spec.md
- [   ] backend--user/spec.md
- [   ] backend--user-department/spec.md
- [   ] backend--user-team/spec.md
- [ X ] frontend--admin-goal/spec.md
- [ X ] frontend--admin-goal-archive/spec.md
  差异：直接把已归档目标恢复进行中要求后端拒绝，但 backend--goal 只限定两种状态及通用状态修改，缺少对应转换限制。
  解决策略：① 推荐：由 backend--goal 明确不可恢复转换，本页面引用该合同；② 若产品仅要求页面不提供恢复，收窄本页直接请求的拒绝断言，待确认后端恢复能力后再修改。
- [ X ] frontend--admin-home/spec.md
  差异：Scope 仍称 master 只有占位页，与现有已接入真实统计的页面及同规格业务要求不符。
  解决策略：① 推荐：移除易过时的实现状态句，保留页面范围和行为；② 更新为当前实现事实，并注明对应提交。
- [ X ] frontend--admin-operation-audit/spec.md
  差异：页面禁止 before/after 差异或原始 JSON 的表述未区分安全快照分栏，与 frontend--admin-reference-appearance 已确认的前后快照展示及 backend--admin-audit-log 返回的安全快照衔接不清。
  解决策略：① 推荐：允许已脱敏白名单快照的前后分栏，禁止原始请求/响应及自动差异推断；② 引用参考外观规格的快照布局，删除易误解为禁止快照本身的重复表述。
- [   ] frontend--admin-organization/spec.md
- [   ] frontend--admin-personnel/spec.md
- [ X ] frontend--admin-reference-appearance/spec.md
- [   ] frontend--admin-shell/spec.md
- [ X ] frontend--admin-task-history/spec.md
- [ X ] frontend--client-entrypoints/spec.md
- [   ] frontend--design-language/spec.md
- [   ] frontend--field-ai/spec.md
- [   ] frontend--field-calendar/spec.md
- [   ] frontend--field-daily-plans/spec.md
- [   ] frontend--field-holiday-calendar/spec.md
- [   ] frontend--field-home/spec.md
- [   ] frontend--field-home-expanded/spec.md
- [   ] frontend--field-journal/spec.md
- [   ] frontend--field-navigation/spec.md
- [   ] frontend--field-notification/spec.md
- [   ] frontend--field-person-calendar/spec.md
- [   ] frontend--field-personal-top-tasks/spec.md
- [   ] frontend--field-profile/spec.md
- [   ] frontend--field-tag-management/spec.md
- [   ] frontend--field-task-detail/spec.md
- [   ] frontend--field-task-overview/spec.md
- [   ] frontend--people-lookup/spec.md
- [ X ] procedure--ci-pipeline/spec.md
  差异：Jenkins 不需要容器运行时的要求与 standard--backend-admin-web-hosting 强制从最终镜像执行发布前 HTTP 验证缺少执行位置衔接；部署目标操作仅限镜像构建与启停，未包含已规定的迁移、持久化目录准备及发布后验证。
  解决策略：① 推荐：明确最终镜像在部署目标的隔离候选实例验证，保留 Jenkins 无容器要求，并补齐部署前后步骤；② 在具备容器能力的独立验证环境完成镜像验证，再交给 Jenkins 部署，明确源码和镜像版本衔接。
- [ X ] procedure--prototype-workflow/spec.md
  差异：“规格与未决问题只存在 master”的绝对表述未限定已结束的原型模式，与当前 dev 集成及普通功能分支携带 OpenSpec 的协作方式冲突；本轮按用户要求以 checklist.md 记录走审差异，未将其改造成新的 QUESTIONS 排版。
  解决策略：① 推荐：将 master 单向原型约束限定到该历史原型模式，当前功能分支遵循现行协作要求；② 将已结束的原型专属流程整体迁入历史记录，主规格保留仍适用的对齐与问题清退规则。
- [ X ] procedure--spec-naming/spec.md
- [ X ] standard--api-read-pattern/spec.md
- [ X ] standard--backend-admin-web-hosting/spec.md
- [ X ] standard--backend-api-contract/spec.md
  差异：“规格不复制端点或字段清单”与各后端规格现行接口面、请求形状等行为合同相冲突，未区分行为约束与 OpenAPI 机械定义；daily-item 的范围完整集合例外未在统一非分页枚举中明确引用。
  解决策略：① 推荐：明确 OpenAPI 承载机器契约、业务规格承载输入输出语义及约束，引用现有非分页业务例外；② 将“不得复制”限定为不得人工维护第二份机器契约，非分页例外逐项引用所属规格。
- [ X ] standard--backend-containerized-deployment/spec.md
  差异：启动宽限期场景仍以应用启动执行数据库迁移为前提，与 standard--backend-data-access 的启动不改表、迁移先行约束未区分执行阶段。
  解决策略：① 推荐：迁移在应用开放前独立执行，启动宽限期只覆盖应用就绪；② 若保留启动编排迁移，区分外部启动编排与应用进程，应用本身仍只校验结构。
- [ X ] standard--backend-data-access/spec.md
  差异：末尾仍要求“任务及其关系表沿用 disabled”，与 task.disabled 完整退役冲突；“启动时不改表”与“空库启动执行全部迁移”场景相互冲突；仓储所有集合分页的通则未引用 top10、范围完整集合等既有例外。
  解决策略：① 推荐：任务实体与关系失效字段分开说明，空库先执行迁移再启动，集合分页引用共享读取规格的例外；② 移除末尾重复命名及分页细则，统一引用各实体生命周期与共享读取合同。
- [ X ] standard--backend-data-model-common/spec.md
  差异：迁移导出使用 actorUserId=0、SYSTEM 的既有例外，与 backend--admin-audit-log“真实操作者”“不伪造系统用户”的通则衔接未明示；部门归档清个人十大顺序的合同与 backend--department 接口表“关联不写入/保持不变”冲突。
  解决策略：① 推荐：明确一次性迁移审计的 SYSTEM 快照例外，部门接口补明仅清 display_order、关联行及 disabled 保留；② 将迁移审计和普通业务审计分别引用，部门接口以引用归档条款取代重复描述。
- [ X ] standard--backend-server-foundation/spec.md
  差异：services 现行实现未遵循领域 Service 门面、Module 实现及跨领域调用规则；组织授权不存在语义在 backend--department、backend--team 中被误写为“无条件授权缺失返回 NOT_FOUND”，与本规格基准无权返回 FORBIDDEN 冲突。
  解决策略：① 推荐：保持现行分层规格，按五个领域分工修正服务实现；组织错误条款统一为无权 FORBIDDEN、已授权且目标不存在 NOT_FOUND；② 先完成组织错误文字对齐，服务重构按依赖顺序分批交付，每批保持既有业务行为。
- [ X ] standard--backend-transport-security/spec.md
  差异：全部对外流量必须加密的通则与缺省关闭 TLS、明文正常启动的场景未区分本地/生产适用范围；容器部署规格也未声明由谁保证生产启用。
  解决策略：① 推荐：生产对外端点强制 TLS，默认明文仅限未对外暴露的本地环境，由部署配置保证生产启用；② 启动时区分明确的生产配置与本地配置，生产缺少 TLS 配置拒绝开放。
- [ X ] standard--client-certificate-trust/spec.md
- [ X ] standard--code-style/spec.md
  差异：关联表独立场景仍将已退役的 user_department/user_team 作为当前关系表示例，与单值归属规格不一致；Java Service/Module 分层的权威要求实际位于 standard--backend-server-foundation。
  解决策略：① 推荐：改用仍有效的 task_user/tag_target 示例，Service/Module 要求继续引用服务端基础规格；② 删除已退役表的举例，仅保留“当前有效关联表各自成规格”的通则。
- [ X ] standard--codearts-traceability/spec.md
- [   ] standard--frontend-visual-style/spec.md
- [ X ] standard--pull-request-format/spec.md
- [ X ] standard--repo-layout/spec.md
  差异：根目录只允许三个目录，与 standard--code-style 要求入库的 githooks/、procedure--ci-pipeline 要求的 .github/workflows/ 冲突。
  解决策略：① 推荐：三个目录限定为产品与规格目录，允许已有仓库基础设施目录；② 明确枚举 githooks/、.github/ 等基础设施例外，不搬移现有工具。
- [ X ] standard--scope-boundaries/spec.md
  差异：主页自身不提供录入入口，与 frontend--field-home、frontend--field-daily-plans 的首页每日事项新增入口冲突；任务审核范围只列待审核/接受/驳回，未纳入已确认的验收请求流程。
  解决策略：① 推荐：主页允许既有私有每日事项入口，审核范围列明任务审核和验收两类，继续禁止通用工作流；② 边界规格不重复列举页面动作或任务状态，分别引用首页及任务状态机。
- [ X ] standard--self-contained-build/spec.md
  差异：已正确允许节假日后台集成，但 backend--ai-report 仍宣称模型是唯一外部网络集成。
  解决策略：① 推荐：修正报告规格的“唯一”措辞，统一引用本规格；② 报告规格仅描述本模块的模型网络调用，不再对其他模块作全局断言。
- [ X ] standard--test-coverage/spec.md
- [   ] QUESTIONS.md
- [   ] openspec/changes/archive/2026-11-25-align-task-department-e-field/QUESTIONS.md
