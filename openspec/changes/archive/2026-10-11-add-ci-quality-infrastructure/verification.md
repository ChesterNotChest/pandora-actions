# 本地验收记录

验收日期：2026-10-10。分支：master。版本基底：a9f4018；PR 格式部分先提交于 eb635b6。本次不合入业务规格迁移分支。

## 结果

| 检查 | 结果 | 证据与范围 |
| --- | --- | --- |
| PR 校验器 | 29 tests passed | NEW/FIX 单栏、占位、HTML 注释、围栏、验证缺项及 event JSON；DSH 实现，主代理复跑并审查 |
| 全部基础设施脚本 | 44 tests passed | 包含覆盖率解析、缺失/损坏报告、指标缺席、测试库边界和契约漂移 |
| OpenSpec | 30 passed / 0 failed | 29 份主规格和本次 change，`--all --strict` |
| Java | 8 tests passed | 共享 `backend` 入口，Maven verify 与 JaCoCo XML/HTML 均成功 |
| Flutter | 6 tests passed | 共享 `frontend` 入口，锁文件检查、analyze、测试及 LCOV 均成功 |
| 管理端 Web | build passed | 共享构建入口；CanvasKit 本地化、中文字体内嵌检查通过 |
| 契约完整链路 | passed | 独立 MySQL 8.4 / pandora_ci；实际启动服务、健康检查、导出、两个契约快照比较、生成、分析和产物漂移检查 |
| 真实漂移失败 | expected failure | 临时向客户端输入增加 `/ci-drift-probe`，完整 CLI 以非零退出并指出客户端输入漂移；原文件在 finally 恢复 |
| 工作流静态校验 | passed | actionlint 1.7.12 检查两个 workflow；actions 固定至已核验的 release commit SHA |
| 权限矩阵结构 | content unchanged | 去掉新增 WHEN/THEN 场景后，文件内容与原 HEAD 完全一致 |
| Jenkins 镜像定义 | shell syntax passed | 保持不含 COPY/ADD；所有 RUN 块通过 Bash 语法检查，新增 Python/Node/junit 前置依赖；官方 Node 22.23.3 Linux 归档 SHA256 校验通过 |

## 覆盖率基线

Java 行：16/39 = 41.03%；分支：0/6 = 0.00%。Flutter 行：83/105 = 79.05%；分支未采集。范围与排除项记录于 scripts/ci/coverage-baseline.json 和 README.md。指标只报告，不设置百分比门槛，不表示业务场景完整验收。

## 处理的缺口

- Q-50：完整契约检查接入 Actions，链路与漂移拒绝已实测；主规格同步，未决条目清退。
- 生成器默认输入范围没有 openapi/：显式纳入输入，并补齐 Chopper/JSON 运行时与生成器依赖，版本化两个契约输入和生成物。
- 本机 HTTP_PROXY 影响 Flutter 测试的回环通信：共享入口对测试子进程添加 NO_PROXY，保留下载代理。
- Q-48 当时以「本机 AOT/APK 工具链崩溃、APK 一项受阻」记入台账；该阻塞现已真实解除：原型流程已明确员工端 APK 由本机构建、CI 不承担 APK，缺少设备或模拟器也不阻塞构建与交付并须如实标注安装运行状态（见 `procedure--prototype-workflow`），本机 Flutter 工具链已实际完成本节所列测试与构建。本节据实修正该条阻塞说明，但不据此声称 APK 已在设备上安装运行，也不声称业务代码或数据库已实施。
- 共享目录允许存放唯一一份契约生成客户端及其 DTO，两端共同引用；该口径由业务规格维护，基础设施验收只检查生成链路与漂移。

## 验证边界

测试与构建在本机 Windows 的 JDK 17 / Flutter 3.47.5 执行。清除 build_runner 缓存后，完整契约链路再次通过，生成了五份 Dart 文件且没有版本差异；独立测试数据库容器与其临时卷已清理。

Actions 声明的 Linux jobs 已通过静态检查，尚未推送和远端运行；本地结果不冒充 GitHub 成功记录。Jenkins 部署阶段没有执行，也没有重建在线 Jenkins 镜像；启用新 Jenkinsfile 前必须更新构建镜像并保留 JENKINS_HOME。Docker CLI 不支持 `build --check`，因此只进行 RUN 块语法检查，不声称完整镜像已构建。分支保护须在首轮远端检查确认后，将 quality-gate 和 pr-format 配为必需检查，操作说明见 scripts/ci/README.md。

## PR 格式规则跟进

按需求方补充，验证说明与通过率改为可选，模板不再要求末尾验证栏。正文只有有效 NEW/FIX 条目也可通过，空交付条目仍失败；可选验证中的条目不能冒充交付条目。更新后全部脚本测试 47 项通过，当前 PR #1 已删除末尾验证表述并通过新校验器的本地检查。此跟进不改变实际 CI 测试和覆盖率报告。
