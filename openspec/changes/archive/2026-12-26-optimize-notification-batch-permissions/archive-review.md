# 归档核验

日期：2026-12-26
核对基线：归档前 dev 的 e9b40a49

## 结论

原 tasks.md 为 22/22。现行行为仍按代码和测试源码核对，未将旧清单当作本次验证。

按通知与权限模块实现以及现有测试源码，将每个通知请求中的权限事实批次读取及事件类型筛查并入 backend--notification 和 backend--role-permission 主规格及 test-plan。原通知事件类型、目标查看资格和收件人关系语义均保留。

## 已核实范围

NotificationDeliveryRules 建立请求级 ReadBatch 和 ResourceKey 去重，批次收集关联任务、客户和用户事实，并按事件类型复用范围访问判断。通知集合读取继续使用与详情、未读及已读写入相同的当前资格规则。跨请求不复用权限缓存。

主规格各加一项权限批次检查与事件候选过滤要求。test-plan 对应源码有批次去重、权限筛查和 HTTP 查询定位。

## 覆盖边界

Repository.findFreshScalars 是静态实现核对，缺少专门测试定位。MySQL 通知测试未执行生产 SQL；SQL 计数断言没有覆盖 JdbcTemplate 组织快照查询及部分内存测试事实。此次未运行产品测试、数据库测试或构建。原任务、计划和审查材料保留。