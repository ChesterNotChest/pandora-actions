# frontend--admin-home Specification

## Purpose

兼容原管理端首页书签。独立首页和日志绿墙展示已退役，登录后默认进入目标管理。四项实时计数移至客户导入工作区。

## Scope

- 规格类型：路由兼容。
- 对应对象：管理端旧根地址 `/`。会话恢复、准入与默认导航由 `frontend--admin-shell` 负责。

## Requirements

### Requirement: 旧首页地址兼容
管理端 SHALL 只保留旧首页根地址作为兼容入口，沿用会话恢复和准入流程。准入后 SHALL 将该地址替换为目标管理，不挂载旧首页，不创建返回循环。旧书签不授予新权限。

#### Scenario: 旧根地址与返回栈
- **WHEN** 管理员通过旧书签访问部署根路径 `/admins/`（应用内 `/`），完成会话恢复与准入
- **THEN** 地址替换为应用内 `/goals`，只展示目标管理，未渲染旧首页、未加载客户导入计数或日志绿墙，浏览器返回不会重复进入旧根地址

## 边界与依赖

在岗人数、部门数、团队数和目标数由 `frontend--admin-customer-import` 展示，数据来源分别见 `backend--user`、`backend--department`、`backend--team` 和 `backend--goal`。旧首页不再读取日志绿墙，保留 `backend--journal` 聚合能力，系统日志统计和员工个人统计不受影响。

## CodeArts 关联

下表保留原首页需求的历史归属。现行兼容范围仅包含本规格定义的旧地址跳转。

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 历史关联范围 |
|---|---|---|---|
| 公共能力 | Epic | [71163317 &#91;非功能性需求&#93;公共基础与工程规范](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317) | 管理端有首页并展示统计信息、绿墙按业务日期聚合真实日志量、首页各指标取自各自实体的真实计数、首页统计跨模块聚合且不建立统计表 |
| 公共能力 | Feature | [71163944 管理端首页跨模块指标](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163944) | 管理端有首页并展示统计信息、绿墙按业务日期聚合真实日志量、首页各指标取自各自实体的真实计数、首页统计跨模块聚合且不建立统计表 |
| 公共能力 | Story | [71163510 管理端首页指标：跨模块真实计数](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163510) | 管理端有首页并展示统计信息、绿墙及范围展示尺寸、首页绿墙内容填充卡片 |
| 公共能力 | Story | [71163947 管理端首页五项指标取自各表真实计数](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163947) | 管理端有首页并展示统计信息、首页各指标取自各自实体的真实计数、绿墙按业务日期聚合真实日志量、首页统计跨模块聚合且不建立统计表 |
