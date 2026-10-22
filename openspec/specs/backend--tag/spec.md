# backend--tag Specification

## Purpose

定义任务与个人日志共用的标签实体、颜色值与公司级管理合同。标签定义仅由创始人维护，引用随定义修改而更新，删除解除标记但不删除业务目标，与任务状态、日志正文及报告数据保持独立。

## Requirements

### Requirement: 标签定义与 HEX 颜色持久化
系统 SHALL 新增 `tag` 表，至少保存 `tag_id`、`content`、`color_tag_HEX` 及逻辑删除标志。名称 SHALL 去除首尾空白后非空且不超过 50 个 UTF-16 码元；颜色 SHALL 接受 `#RRGGBB` 格式并统一返回大写 HEX，不把透明度写入该值。标签 SHALL 在当前公司共用，不按作者建立私有标签，不新增租户参数。

#### Scenario: 自选颜色
- **WHEN** 创始人创建名称合法、颜色为 `#12abEF` 的标签
- **THEN** 保存该定义并返回 `#12ABEF`，任务和日志共用同一标签 id

#### Scenario: 非法颜色
- **WHEN** 输入颜色名、缺少井号、非法十六进制或带透明度的八位 HEX
- **THEN** 返回 `VALIDATION_FAILED` 且不改变标签

### Requirement: 只有创始人管理标签定义
系统 SHALL 仅允许有效职位为 `FOUNDER` 的用户创建、编辑、删除标签；管理员 SHALL NOT 因与创始人层级相同而获得管理权。所有已登录用户 SHALL 可以分页列举未删除标签供选择。接口 SHALL 为 `GET/POST /api/tags`、`PUT/DELETE /api/tags/{tagId}`；分页使用 page、size，默认 20、最大 100，按 tag_id 升序返回，不增加搜索或统计接口。

#### Scenario: 管理员不能创建
- **WHEN** 管理员、部门老总、团队长或员工直接调用标签创建或编辑接口
- **THEN** 返回 `FORBIDDEN`，没有新增或改动

### Requirement: 标签修改和删除传播到引用
标签名称和颜色修改后，下一次成功读取引用目标或刷新页面 SHALL 展示新定义，不保留旧名称或颜色快照。删除 SHALL 逻辑删除标签并使其全部标记关系失效，任务和日志本身 SHALL 保留。删除首个标签后任务颜色 SHALL 依次使用下一个仍有效标签，无有效标签时使用中性色；与标签删除并发的标记写入 SHALL NOT 留下有效的已删除标签引用。

#### Scenario: 删除不删目标
- **WHEN** 创始人删除一个被任务和日志引用的标签
- **THEN** 该标签不再可选，目标仍存在，引用不再对外显示，任务颜色重新计算
