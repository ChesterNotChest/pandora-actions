# frontend--field-tag-management Specification

## Purpose
定义 App 内创始人维护共享标签的页面及固定十二色选择流程，支持真实持久化的创建、改名、改色和删除。

## Requirements

### Requirement: 创始人在 App 管理共享标签
App SHALL 通过我的页面的创始人专属入口提供标签管理，支持分页、创建、改名、改色及确认删除；其他用户只可按目标权限选择标记。名称仍不可重复。删除确认 SHALL 说明会解除任务与日志的该标签标记，不删除目标内容，服务端独立校验权限。
#### Scenario: 非创始人进入
- **WHEN** 非创始人直接访问管理页或会话职位变更
- **THEN** 不允许管理操作，如实显示限制，服务端拒绝越权

### Requirement: 标签表单直接选择固定十二色
创建和编辑弹窗 SHALL 在名称输入下直接展示四列三行十二色：红、橙、黄、黄绿、绿、青、天蓝、蓝、靛、紫、粉、灰。SHALL NOT 自动随机配色、读取全部标签以避开重复色，或提供连续调色盘和 HEX 输入。允许与其他标签同色。色块 SHALL 有色名、选中勾选和边框，提供实时名称与颜色预览；布局适应浅深主题、窄屏、键盘及放大字号，必要时纵向滚动。保存请求在途时，弹窗 SHALL 阻止遮罩点击、系统返回和取消关闭，SHALL 禁止重复提交；保存结果 SHALL 只生效一次。成功 SHALL 关闭弹窗并刷新父列表；失败 SHALL 保留名称、颜色和错误并允许重试；空闲取消 SHALL NOT 提交。
#### Scenario: 弹窗内选色
- **WHEN** 用户点击创建标签并选择一个色块
- **THEN** 原弹窗内更新选中和预览，无需打开另一调色页面；填写名称并明确选色后才允许创建
#### Scenario: 编辑已有标签
- **WHEN** 用户打开已有标签的编辑弹窗
- **THEN** 预设色对应色块选中；非预设旧色保留原值和预览，直到主动选择预设色才替换，不自动改写
#### Scenario: 取消或保存失败
- **WHEN** 用户取消或请求失败
- **THEN** 取消不提交；失败保留名称及所选颜色供修改或重试，不随机改变选择
#### Scenario: 保存中等待
- **WHEN** 保存请求尚未完成时用户点击遮罩、按系统返回或尝试重复保存
- **THEN** 弹窗不关闭、取消不可用且不发起第二次提交；完成后成功只生效一次并刷新父列表，失败保留表单、名称、颜色和错误供重试

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 标签 | Epic | [71303301 共享标签定义管理](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71303301) | 创始人在 App 管理共享标签、标签表单直接选择固定十二色 |
| 标签 | Feature | [71303302 标签定义与管理](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71303302) | 创始人在 App 管理共享标签、标签表单直接选择固定十二色 |
| 标签 | Story | [71303303 标签定义与创始人管理](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71303303) | 创始人在 App 管理共享标签、标签表单直接选择固定十二色 |
