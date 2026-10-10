# Design

## Context

master 当前有 Jenkins 构建部署流水线、八个 Java 测试和六个 Flutter 入口测试，没有 Actions 或覆盖率插件。契约由现有 export-openapi 和 generate-clients 脚本生成；生成目录尚未跟踪，不能把它误当成版本化客户端快照。动机见 proposal.md，未决业务合同继续引用 QUESTIONS.md。

## Goals / Non-Goals

**Goals**：PR 得到可复现的回归结果、覆盖率报告及格式反馈；本地、Actions 和 Jenkins 使用共享命令；导出与生成漂移能阻断检查。

**Non-Goals**：业务功能、页面迁移、部署凭据及覆盖率高分优化；不替其他分支做业务决定，不把覆盖率当成需求正确性证明。

## Decisions

- Actions 以 Linux 运行规格、Python 校验器测试、Java verify、Flutter analyze/test/Web 构建及契约检查。PR 创建/更新触发回归，正文 edited 只触发独立 PR 格式工作流，避免文案修改重跑构建。push master 和手动触发支持代码检查。两份工作流均不定义 merge queue；该机制需要另行约定 PR 元数据检查策略，防止队列等待一个只监听 PR 的必需检查。
- PR 格式校验使用 Python 标准库读取事件 JSON；不插值 PR 文本到 shell。NEW/FIX 至少一个栏目有非占位条目，栏目可省略，允许另一栏写无；验证说明、通过率和 COMING 均为可选内容，不要求正文末尾补充；实际执行结果由 Actions 提供。注释和 fenced 示例不能满足内容要求。Git hook 继续校验 commit 的 NEW/AMEND/FIX，不把 PR 格式套在 commit 上。
- 共享入口使用 scripts/ci，Java verify 生成 JaCoCo XML/HTML，Flutter test --coverage 生成 LCOV。报告记录行覆盖率，后端另外记录分支覆盖率；没有采集到的指标标为缺席。初期 report-only，基线来自实际执行，不加入拍脑袋的全仓阈值。生成代码排除范围明确，普通业务代码不排除。
- 契约检查要求独立测试数据库，比较服务端导出和客户端输入与版本控制中的规范化 JSON，并调用既有生成脚本。生成物纳入版本控制并在 CI 重新生成，静态分析检查产物，漂移阻断检查；不通过新增手写 DTO 或决定共享目录问题来解决 Q-59。
- Jenkins 调用共享的规格、脚本测试、Flutter 与服务端检查，再沿用先构建客户端、后打包服务端、部署与健康验证。完整契约链路由 Actions 的独立 MySQL 服务承接；Jenkins 没有嵌套 Docker，不强制新增数据库服务或借用部署数据库。结果与源码版本相联系，测试失败不部署。
- Actions 固定工具链与第三方 action 版本，上传报告不依赖外部覆盖率账号。检查本身不持有部署密钥；必需检查在仓库规则中启用。
- 既有「流水线不依赖容器运行时」场景具体指 Jenkins 部署环境；明确该边界，使 Actions 使用临时测试服务与部署目标构建镜像的规则并存。
- Jenkins 自足镜像补齐 Python、固定 Node 22.23.3 及 junit 插件，Node 归档核验官方 SHA256。更新镜像需要保留 JENKINS_HOME；本轮提供可评审的镜像定义，不重启在线 Jenkins。

## Risks / Trade-offs

- Windows 本机 Flutter 测试曾存在工具链崩溃 → 使用现有工具链实际验证并记录结果，Actions 用固定版本 Linux 环境。
- 公共 GitHub runner 首次下载成本较高 → 缓存 Maven 和 Flutter 依赖，分离并行任务，给任务明确超时。
- master 的权限矩阵正文超过 strict 长度限制 → 保留矩阵和说明原文，把表放入完整 WHEN/THEN 场景，只改变文档结构。
- 本地通过不代表 GitHub 已执行 → 本次记录区分本地命令、静态工作流检查与首次远端运行；不自动推送或触发部署。

## Migration Plan

完成规范、实现和本地验收后同步主规格，按仓库钩子提交。工作流随代码推送可执行，PR 模板和默认分支的 PR 格式工作流在合入默认分支后生效。仓库规则建议要求 specs、backend、frontend、contract 与 PR 格式检查。Q-50 只有完整链路实现并验收后清退；运行环境问题保留原编号。

## 实现发现

初次生成产出 0 文件的原因是 build_runner 的默认输入范围没有包含 openapi/，不是空 paths 本身。显式纳入该目录后空契约也可生成客户端骨架；同时补齐生成器要求的 Chopper、JSON 运行时和生成依赖，不新增业务接口。生成物按原有 build.yaml 的共享目录产出，Q-59 的两端份数与共享目录语义仍由业务规格维护者决定。
