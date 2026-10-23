## ADDED Requirements
### Requirement: 下级日志按人员日期筛选
下级日志列表 SHALL 接受可选 creatorKeyword、start、end。人员条件按创建人姓名/账号忽略大小写的字面子串匹配，空串等价未筛选；日期缺省最近十个业务日。数据和 total SHALL 使用相同授权、人员、日期和排除本人条件，按业务日期倒序及 id 倒序分页；逆序日期拒绝，任何筛选均不可扩大权限。
#### Scenario: 人员与日期共同过滤
- **WHEN** 用户设置人员关键词与有效日期范围
- **THEN** 仅返回符合条件的可见非本人日志，total 与分页同源
