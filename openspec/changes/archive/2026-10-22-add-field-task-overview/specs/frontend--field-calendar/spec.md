## ADDED Requirements

### Requirement: 下属任务总表入口
视图页面 SHALL 在月、周、日共用页眉中提供下属任务总表按钮，打开 `frontend--field-task-overview` 定义的授权任务总表。总表 SHALL 独立于日历日期筛选，返回保留原层级和日期，既有新建按钮和三级视图交互保持可用。

#### Scenario: 从任一日历层级查看全部任务
- **WHEN** 用户在月、周或日视图点击下属任务总表按钮
- **THEN** 打开可分页读取全部授权任务的总表，返回原日历上下文
