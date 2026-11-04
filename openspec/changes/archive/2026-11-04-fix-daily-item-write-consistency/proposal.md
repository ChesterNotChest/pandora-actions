# Proposal

## Why

每日事项同一条目的写入响应可能乱序，旧请求失败会覆盖后一次成功结果；首页首次读取被中断后也可能无法自动恢复。审查还发现表单、隐藏事项浮窗和首页规格的细节需要对齐。

## What Changes

- 同一事项在写入途中拒绝再次移动、编辑和删除，明确提示用户稍后重试；不同事项互不阻塞。
- 首页摘要首次读取中断或失败后再次可见时可重新读取，已完成的数据同日复用。
- 表单本地检查 200 个 UTF-16 代码单元的内容上限；隐藏事项浮窗跟随数据刷新。
- 修正首页主规格 Purpose/Scope 与尚未归档的关闭审核 delta 所引用的首页摘要口径。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

- `frontend--field-daily-plans`：事项写入互斥、表单长度限制、浮窗刷新一致性。
- `frontend--field-home`：摘要在中断后重新可见时恢复读取。

## Impact

员工端首页控制器、每日事项控制器及表单、浮窗、对应 Flutter 测试及 OpenSpec 文档；不变更服务端接口。
