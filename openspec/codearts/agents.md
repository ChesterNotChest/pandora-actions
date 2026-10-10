# DSH 责任登记

工作区：`E:\AI\pandora-actions`。模型：`aliyun-maas / deepseek-v4.1-flash`，`high`，标准 preset；权限按用户要求为 `danger-full-access`。文件所有权仍受任务约束。

| 职责 | 代理 ID | 文件所有权 | 审查后下一步 |
|---|---|---|---|
| CLI 支持 | b740f2b5-1444-4f0a-98a6-2279114379b2 | scripts/、cli-evidence.md | 模块代理使用经审查的录入工具 |
| 用户 | 0e83f552-82cb-4abc-a225-fca0f0140f4c | modules/user/ | 修订、远端录入、backend--user 关联区 |
| 任务 | bf8a2251-6584-486f-9bd1-12d582c33404 | modules/task/ | 修订、远端录入、backend--task 关联区 |
| 日志 | 7a5bebbb-e838-43fb-bab2-391c15c6b839 | modules/journal/ | 修订、远端录入、backend--journal 关联区 |

## 观察方式

首批任务的原生完成回调注册返回 `setup_failed / socket hang up`，未建立有效回调。代理任务仍独立运行，使用同一代理 ID 的 completion wait 接收结果；不据观察失败重启任务。

其余模块分批派发后补入登记。后续阶段继续同一个模块代理的会话；共享页面关联区串行整合。
