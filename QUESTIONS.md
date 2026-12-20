# QUESTIONS

| 分类 | 数量 |
|---|---:|
| 全天任务（feat-work-all-day） | 0 |
| 删除与翻月（feat-u-shall-not-DELETE） | 0 |
| 实现决策（feat-better-for-eyes-6） | 0 |
| 关闭审核（task-close-review） | 0 |
| App 截图归档（feat-app-fronted） | 0 |
| 头像入口（feat-better-for-eyes-7） | 0 |
| 旧测试映射（fix-upload） | 0 |
| 通知归档（feat-announcement-system-backend） | 0 |
| 任务列表字段与筛选（feat-task-list-apperence） | 0 |
| 每日事项（feat-personal-plans-matter-backend） | 0 |
| 首页每日事项（feat-personal-plans-matter-frontend） | 0 |
| 资料与个人置顶（feat-better-for-eyes-8 至 10） | 0 |
| 管理端组织与人员（moyi-feat-fronted-admin） | 0 |
| 任务 C 组织事实归属与依赖接线（moyi-phase-one-C） | 0 |
| 分工A 身份归位（refactor-service-a-identity） | 0 |
| 人员工作区（redesign-admin-personnel-workspace） | 0 |
| 客户 App（feat/add-customer-b-app） | 0 |
| 员工合同 Web 右栏（add-employee-contract-b-web） | 0 |
| 客户对接、导入与后台通知计划（plan/customer-liaison-import-and-notifications） | 0 |
| 客户导入 Web 与对接审核（plan/customer-import-web-and-liaison-review） | 0 |
| 合同到期管理员提醒（plan/customer-contract-enhancements） | 0 |
| 合同识别与薪资（plan/customer-contract-enhancements） | 0 |
| MySQL 与连接池采集（feat/add-load-test-mysql-hikari） | 0 |
| 管理端视觉重构（feat-better-for-eyes-11 至 16） | 0 |
| 合计 | 0 |

## 已有员工合同预填决策记录

- feat-better-for-eyes-17（已决）　`moyi-prefill-existing-employee-contracts` 基于 `74b06716d`。此时 dev 尚无识别与月薪生成接口，按已评审契约在前端适配器复用共享客户端，创建请求沿用生成 DTO 的日期序列化。待基础变更刷新生成客户端后移除过渡接线。后端、OpenAPI、共享预览由各自变更提供，合并前需核对依赖。

## 管理端视觉重构决策记录

- feat-better-for-eyes-11（已确认）　#136 已合入 dev，按用户决定另开实现 PR。同步到 11f7a8485，保留 optimize-admin-web-loading 的分段加载与组织 API 的权限边界。启动等待期间不创建临时导航栈，旧根地址替换到目标管理，保留业务深链。
- feat-better-for-eyes-12（已决）　沿用 #133 及后续导入修改中的预览投影、草稿编辑与原子提交。原首页四项独立计数接入客户导入，停用绿墙读取，保留服务端接口。组织归档复用原授权入口与只读历史。
- feat-better-for-eyes-13（已决）　双栏限于共享登录的管理端变体，员工端继续使用原风格与布局。管理端深色保留原色板和胶囊外观，紧凑密度与浅色一致。
- feat-better-for-eyes-14（已确认）　按首轮截图反馈对照 SVG 调整管理端浅色分区外框、内部细线、线性图标与强调配色。保留独立统计卡业务圆角，人员资料和合同视图均保留授权合同状态列。
- feat-better-for-eyes-15（已确认）　用户要求日志操作详情改在当页右侧展示，取代 #136 中保留弹窗的约定。窗口过窄时在原页返回列表。中文释义附在脱敏快照原键旁，原值、复制和权限边界不变。
- feat-better-for-eyes-16（已确认）　按 PR #156 截图反馈，取代第 13 项的深色胶囊约定。管理端明暗共用直角工作区、导航、标签、表单和操作控件，独立日志统计卡和内部汇总保留圆角。深色保留原色板与图标，员工端不变。
