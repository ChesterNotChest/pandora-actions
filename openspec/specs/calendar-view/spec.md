# calendar-view Specification

## Purpose
TBD - created by archiving change define-field-app-presentation. Update Purpose after archive.

## Requirements

### Requirement: 默认进入月视图
视图页面 SHALL 以月视图作为默认视图。

#### Scenario: 打开视图页面
- **WHEN** 用户从底部导航进入视图页面
- **THEN** 系统呈现月视图

### Requirement: 由月视图进入日视图
月视图 SHALL 允许用户点击某一日以进入该日的日视图。

#### Scenario: 点击某日
- **WHEN** 用户在月视图中点击某一天
- **THEN** 系统进入该日的日视图

### Requirement: 只有月视图与日视图
视图 SHALL 只提供月视图与日视图两种粒度，SHALL NOT 提供年视图或周视图。

> 需求材料后附的视图草图上画了「年 / 月 / 周 / 日」四个切换项，并画了一个带时间轴的周视图。答复已明确：**只做月视图与日视图**，草图上的年与周不作数。

#### Scenario: 粒度只有两种
- **WHEN** 检查视图提供的粒度切换
- **THEN** 只有月与日两种，不存在年与周

#### Scenario: 月视图的样子
- **WHEN** 用户进入月视图
- **THEN** 其形态参照需求材料中作为「月视图好实践」给出的那张参考图

### Requirement: 视图呈现的内容为任务
视图 SHALL 以任务为呈现内容。

#### Scenario: 某日的日视图内容
- **WHEN** 用户进入某一日的日视图
- **THEN** 其中呈现的是任务，而不是日志或其它对象

### Requirement: 参考实现不构成要求
系统 SHALL NOT 因参考应用的界面实践而被要求实现其特有能力。

#### Scenario: 参考图含本系统不需要的能力
- **WHEN** 检查外部参考应用的月/日视图截图
- **THEN** 其中出现的「日程/待办」双分栏、底部的「专注」「统计」等入口，不构成本系统的实现要求

#### Scenario: 参考图仅约束风格取向
- **WHEN** 参考图被引用
- **THEN** 其作用是提供视图风格上的取向参考，而不是规定本系统的功能构成
