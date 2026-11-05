# frontend--admin-reference-appearance Specification

## Purpose
TBD - created by archiving change restyle-admin-reference-previews. Update Purpose after archive.

## Requirements

### Requirement: 管理端参考图视觉
管理端 SHALL 使用独立浅色主题、品牌侧栏、渐变工作区、面包屑与页面标题，并根据用户提供的八张参考图呈现页面内容。

#### Scenario: 浏览管理端
- **WHEN** 已准入用户进入首页、人员、组织、目标、归档、系统信息或日志
- **THEN** 页面采用统一蓝色、奶油色与白色面板层级
- **AND** 真实数据、业务权限、筛选、分页、排序与返回操作仍可使用

#### Scenario: 展开日志
- **WHEN** 用户展开操作日志
- **THEN** 宽屏并排呈现记录元信息、操作前快照和操作后快照
- **AND** 窄屏堆叠显示，复制仅使用脱敏内容

#### Scenario: 查看运行环境
- **WHEN** 用户查看系统信息
- **THEN** 三个卡片分别展示平台、构建模式和渲染器事实，并提供可键盘操作的返回首页按钮
