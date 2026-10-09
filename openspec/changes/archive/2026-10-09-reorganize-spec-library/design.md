## Context

当前 master 未创建业务表，业务页面多数只有已确认规格。因此按规格中的逻辑实体、关联关系和页面划分，不根据缺少实现补充新要求。

## Goals / Non-Goals

**Goals**：后端实体表与关联表分别成规格，前端按端和页面成规格，公共机制独立，沿用四类命名前缀。

**Non-Goals**：新增字段、类型、物理表名、业务规则，补齐既有缺口或修改运行逻辑。

## Decisions

- 权限、AI 编排、接口、部署、安全等公共机制独立保留；跨端的 self-contained-build 归入 standard。
- 职称是用户的取值，不另建职称表；示例中的 journal_task 不作为已确认实体。
- 月日视图、展开详情不另造页面；员工端与管理端同名页面分别成规格。
- 用户字段与归属、部门与团队共同字段两条混合要求按原义拆分。任务页列表与详情提取自原日志规格；系统信息页只补录已有代码行为。
- 原权限矩阵缺口及其他未决问题保持原样，台账仅更新定位。

## Migration

| 原规格 | 迁移后落点 |
|---|---|
| `admin-web-hosting` | `backend--admin-web-hosting` |
| `api-contract` | `backend--api-contract` |
| `calendar-view` | `frontend--field-calendar` |
| `client-entrypoints` | `frontend--client-entrypoints` |
| `code-style` | `standard--code-style` |
| `data-access` | `backend--data-access` |
| `design-language` | `frontend--design-language` |
| `home-dashboard` | `frontend--field-home` |
| `profile` | `frontend--field-profile` |
| `prototype-workflow` | `procedure--prototype-workflow` |
| `repo-layout` | `standard--repo-layout` |
| `scope-boundaries` | `standard--scope-boundaries` |
| `self-contained-build` | `standard--self-contained-build` |
| `server-foundation` | `backend--server-foundation` |
| `transport-security` | `backend--transport-security` |
| `backend--containerized-deployment` | `backend--containerized-deployment` |
| `procedure--ci-pipeline` | `procedure--ci-pipeline` |
| `procedure--spec-naming` | `procedure--spec-naming` |
| `data-model` | `backend--ai-report`、`backend--data-model-common`、`backend--department`、`backend--journal`、`backend--journal-piece`、`backend--task`、`backend--task-user`、`backend--team`、`backend--user`、`backend--user-department`、`backend--user-team` |
| `access-control` | `backend--access-control`、`backend--position-permission` |
| `job-title` | `backend--user`、`frontend--admin-personnel` |
| `task-management` | `backend--task`、`frontend--admin-task`、`frontend--field-task` |
| `personnel-management` | `frontend--admin-organization`、`frontend--admin-personnel` |
| `admin-console-shell` | `frontend--admin-home`、`frontend--admin-shell` |
| `field-navigation` | `frontend--field-home`、`frontend--field-navigation` |
| `journal` | `frontend--field-journal`、`frontend--field-navigation` |
| `ai-insight` | `backend--ai-analysis`、`backend--ai-report`、`frontend--field-ai` |

## Validation

42/42 主规格通过严格校验。原 165 条要求均有映射、322 个原场景完整保留；59 个既有历史文件哈希不变。25 个规格外文件仅更新文档定位，运行逻辑和未决问题正文未改。

本次归档的规则 delta、任务与具体链接检查通过。未运行 Flutter/Java 构建或业务端到端测试。

## Record Cleanup

按用户要求，删除重复的新旧规格 delta 副本及额外的快照、脚本、JSON 报告，保留本目录的必要标注。简化前完整记录已保存为本地 ZIP；其中包含逐要求映射、迁移前快照和实际校验输出，可用于复核或恢复。它不是源码工程，不放回工作区供编辑器扫描。

本地完整记录备份：`D:\Mine\code\thirdP\demo-migration-records-20261009-203733.zip`。
