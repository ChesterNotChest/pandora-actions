## Context

审查基于 c05cb1f7；远端 PR 当前为 7fccbe82，已在隔离工作树合入最新 dev@95ceb6b8。原工作区验收笔记和生成文件保持原样。

## Goals / Non-Goals

修复七项审查意见，保持权限、事务、选择范围和 API 枚举。使用已有账号事实和共享树，不增加账号请求或公开人员范围。不运行本地测试。

## Decisions

OrgPerson 保留 AdminUserRecord 已有 username，经部门归属回填仍保留；候选按 id 交集过滤，姓名/账号均可匹配。空候选优先使用字段 emptyMessage，身份过滤导致的空态才建议更换筛选。

任务选人只使用 PeopleLookupRepository，删除 searchAssignable 及全量用户缓存；测试替身直接实现树读取。历史页统一清理详情选择状态，作废世代同步复位加载、错误及重试目标。

快照先按 selection_order/id 读取有效关系，再按此顺序装配标签定义；有序 id 列表参与变化比较。恢复顺序有变化时，通过已有标记服务先移除当前有效关系，再按历史顺序添加；保留已有标签锁、权限校验、TaskRestoreContext 合并和原子回滚。

## Risks / Trade-offs

修复前已按标签 id 保存的历史快照没有原始选择顺序事实，不改写旧版本。用户明确不运行本地测试，补充回归源码但不宣称执行通过。V45 task_versions 只在未合并分支出现，重新编号为 V46；已使用旧编号的本地独立测试库应重建，不自动 repair 或改生产 Flyway 记录。

## Migration Plan

保留 dev V45__daily_item_end_time.sql；任务版本表使用 V46__task_versions.sql。提交前核对迁移编号唯一，记录未执行迁移验证的边界。
