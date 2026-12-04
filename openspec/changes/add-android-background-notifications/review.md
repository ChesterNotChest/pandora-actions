# Plan Review

## Review Record

- Change: add-android-background-notifications
- Reviewer: Codex 父代理，独立审查 DSH 计划。
- Access: read-only；仅写本 review.md。
- Reviewed plan: proposal.md、specs/frontend--field-background-notifications/spec.md、design.md、test-plan.md；对照现有通知列表、路由、会话/传输及 Android 官方后台运行限制。
- Invalidation scope: 规格、设计、承载路径或测试映射的语义变化需重审。
- Scope limit: 计划审查。

## Findings

### 核对结果

- 用户接受约 15 分钟检查及省电延迟。采用标准 WorkManager 唯一周期任务与 flutter_local_notifications；无 FGS、常驻通知、精确闹钟、省电豁免、FCM 或新推流。
- 注册与后台回调已接通：仅 Android 初始化，inputData 传递现有 apiBaseUrl、账号及启用代次；回调复用现有 BackendApi、AuthRepository、FieldApi 与条件读取。
- 启用顺序明确为用户点击、系统权限、普通完整读取并持久化基线、注册周期任务；失败在原通知页重试，不增加确认弹窗或独立设置导航。
- 后台只读持久会话，访问凭据仅在本轮内存刷新。业务 401 允许正常 refresh，成功后重建捕获 Authorization 的 NotificationApiRepository，再重试一次；刷新明确 401 才停止，网络失败不登出。
- 首次基线不提醒历史；新出现且有效未读的通知各提醒一次。分页完整核对后收敛，scan/verify 游标支持跨轮推进，正常无缓存 200 的相同表示可继续。
- 冷启动保留 launch payload，等既有会话恢复与路由就绪后校验账号并消费一次；热启动复用同一链。关闭、退出、切号及撤销权限均取消任务和系统通知。
- test-plan 逐场景映射至三份聚合 Dart 测试及一份 Android 实际插件路径测试；未来断言未勾选，已有深链测试的覆盖范围已单独注明。

无阻断项。可依据本计划生成 tasks；本结论为计划审查通过。

## Verdict

VERDICT: APPROVE
