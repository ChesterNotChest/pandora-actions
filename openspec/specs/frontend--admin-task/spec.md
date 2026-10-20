# frontend--admin-task Specification

## Purpose

管理端任务页面提供原有完整增删改查及两端一致的来源判定。员工端主页右上改为自动获取本人即将到期任务，不再由管理端手动配置“公司十大任务”；管理端不保留该无意义编辑区。具体任务数据仍由 backend--task 承载。

## Scope

- 规格类型：单页面。
- 对应对象：管理端任务管理页（完整任务管理；不含已撤销的公司十大任务设置）。
- 实现状态：规格已确认；当前 master 未实现业务页面。

本规格的视觉呈现 SHALL 采用 `standard--frontend-visual-style` 定义的色彩角色、文字层级、尺寸档位、图标系列及组件状态；本规格负责页面内容、业务动作与页面布局，公共视觉定义由该标准集中维护。

## Requirements

### Requirement: 管理端提供任务的完整增删改查
管理端 SHALL 提供任务的完整增删改查，SHALL NOT 只提供「公司 10 大重要事项管理」这一项能力。

由管理端创建的任务，其来源的判定与员工端创建任务一致 —— 由创建者与查看者的关系决定，不由「是在哪一端创建的」决定。

#### Scenario: 管理端可完整操作任务
- **WHEN** 管理员在管理端操作任务
- **THEN** 可以新增、查看、修改与删除任务

#### Scenario: 两端创建任务无差别
- **WHEN** 同一名用户分别在管理端与员工端创建任务
- **THEN** 两项任务的来源判定规则相同

### Requirement: 管理端任务表单日期使用日期选择器

管理端新建、一般编辑、变更重审与驳回重提表单的开始、截止日期 SHALL 由只读可点击入口打开使用官方中文 Material 本地化的日期选择器编辑，SHALL NOT 提供自由文本日期输入或时分秒控件。提交中日期入口 SHALL 不可打开；选择器返回时若已进入提交中或入口已失效，SHALL NOT 再写回。确认后 SHALL 只改变日历日并保留既有记录的业务时刻，取消或关闭选择器 SHALL 保持原值。起止先后校验、字段错误与提交权限 SHALL 继续按原规则执行，SHALL NOT 因更换输入方式而放宽。

#### Scenario: 取消不改变原值
- **WHEN** 管理员在任务表单打开日期选择器后取消
- **THEN** 草稿中的开始与截止时间保持打开前的值

#### Scenario: 选择日期后仍校验起止顺序
- **WHEN** 管理员通过选择器令截止日期早于开始日期并提交
- **THEN** 显示截止时间字段错误且不创建或保存任务

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 任务 | Epic | [71163452 任务管理](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163452) | 管理端提供任务的完整增删改查 |
| 任务 | Feature | [71163504 管理端任务管理与公司十大任务配置](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163504) | 管理端提供任务的完整增删改查；公司十大任务配置已撤销 |
| 任务 | Story | [71163506 管理端任务完整增删改查](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163506) | 管理端提供任务的完整增删改查 |
