# Design

## Context

见 proposal.md。自动契约检查先比较服务端导出与两份快照，再执行生成和零漂移检查。它已经正确检出用户分支空客户端输入；任务分支使用临时 Linux 工作流生成后通过完整回归。Windows 原生崩溃根因尚未证明，本变更提供稳定执行环境并修正独立的 SDK 混用隐患。

## Goals / Non-Goals

提供可重复执行、可追溯、由开发者取回提交的生成入口。保持现有 required checks、锁文件、依赖和业务实现不变，不把 API 生成与页面适配混为一项。

## Decisions

1. 新增可复用 `refresh-api-client.yml`，从现有 Regression 的 `workflow_dispatch` 独立作业调用，使用所选分支版本，固定 Ubuntu 24.04、Flutter 3.47.5、JDK 17 和独立 MySQL 8.4。只给 contents:read，checkout 不持久化凭据，不使用部署密钥，不推送代码。对工作流或其生成工具的 PR 修改自动实跑同一作业，用真实导出和生成验证入口。
2. 复用 `check_contract.py --refresh` 完成两份快照和客户端刷新；随后记录全部输出的 SHA-256 与实际 checkout SHA、运行链接、Flutter/Dart 版本、锁文件与配置摘要。再运行生成并核对清单，证明重复生成一致。原 Regression 工作流不改为 refresh。
3. 产物按仓库相对路径保存。校验器拒绝不匹配的源提交、缺失/新增/修改的输出及越界路径，避免从旧产物覆盖新源码。开发者确认分支 SHA 后解压、校验、评审并提交；合并多个模块后从整合服务端重新导出。
4. Flutter/Dart 解析在生成脚本内完成，所有调用均引用解析出的绝对工具路径；版本信息进入日志，实际命令失败保持非零退出码。隔离脚本测试验证配对、路径与失败传播。

## Risks / Trade-offs

- 当前 GitHub 默认分支为 master，dev 不是默认分支 → 复用默认分支已登记的 `ci.yml` 手动入口，`gh workflow run ci.yml --ref <业务分支>` 运行已同步 dev 的该分支版本；不要求先升级 master 或更换默认分支。PR 事件同时验证生成工具。
- PR 上测试的源码是合并提交，不是业务分支 HEAD → 清单记录实际 checkout SHA；取回业务生成物须在同步后对业务分支手动运行。
- 真实业务分支可能仍有编译/迁移/契约错误 → 作业如实失败，保留诊断，不改业务或降低门禁。
- Windows 崩溃可能独立于 SDK 配对 → 不承诺修复其根因；CI 固定环境提供替代生成路径。

## Migration Plan

工程 PR 检查通过并获批准后合入 dev。业务成员合并最新 dev，使用该分支手动生成入口，校验并提交本分支派生文件，再跑普通回归。回滚仅撤销工程变更，不自动改写业务契约。OpenSpec 变更记录保留待审查，不自动归档。
