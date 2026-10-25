# 验证记录

日期2026-10-24，分支feat-better-for-eyes；基线origin/dev b7373c1。开工前fetch成功，合并最新dev返回Already up to date。用户明确澄清“所有评论不可删除，并同步实现”。

## 实现证据
- CommentController不含DELETE，CommentService无delete，CommentRepository无find/lock删除专用读取或删除方法，Comment无disable/restore；Hibernate不可变实体、私有legacyDisabled字段不可更新且无暴露方法。
- 前端删除按钮、确认框、组件方法、repository删除端口和适配器删除方法已移除。
- CommentView及TargetComment不含canDelete；运行服务端实际导出的两个OpenAPI快照与生成Dart客户端均无删除路径/方法或canDelete字段。生成物未手工编辑。
- 旧disabled列仅只读过滤已经删除的历史记录，不新增写入、自动恢复或数据清理；决策见QUESTIONS.md feat-better-for-eyes-6。

## 实际测试
独立临时MySQL8.4容器，数据库pandora_ci_comments，不使用开发或生产数据。设置PANDORA_MYSQL_TEST=true、独立DB_HOST/PORT/NAME/USER后：

```text
mvn -B -Dtest=CommentAppendOnlyContractTest,AnnotationMysqlTest test
```

22项全部通过，0失败、0错误、0跳过。AnnotationMysqlTest20项覆盖真实Flyway、InnoDB、权限、发表/分页/目标隔离、三身份旧DELETE404且数据不变、旧记录不恢复；合同测试2项覆盖无路由/无各层删除恢复方法/不可变与响应字段。

```text
flutter test --no-pub --concurrency=1 test/field/annotations test/api_field/annotation_api_test.dart test/field/task_detail/task_detail_page_test.dart test/field/journal/journal_read_page_test.dart --reporter expanded
```

94项全部通过，含两种目标类型本人/他人/新发表评论均无删除入口、发表防重、未知结果不自动重发、长评论、标签、任务详情与日志阅读回归。

使用CI_DB_HOST/PORT/NAME/USER指向上述独立数据库：

```text
python scripts/ci/check_contract.py --refresh
D:/Git/bin/bash.exe scripts/generate-clients.sh
python scripts/ci/check_contract.py
```

首次refresh在Dart生成阶段发生本机运行时崩溃，未记为通过；重新生成成功，最终不带refresh的检查重新从运行服务导出、比对快照、生成客户端、执行整个Flutter工程静态检查并核对生成物无漂移，结果Contract export, client generation and drift check passed。flutter analyze --no-pub结果No issues found。

日志：.cache/comments-backend-tests.log、comments-flutter-tests.log、comments-generate.log、comments-contract-check.log。历史失败记录未删除。

## 边界
未执行全仓库后端或前端全部测试、手机安装包或真实生产验收；不以相关套件通过代替未执行项。不自动恢复旧评论；没有引入编辑、回复或替代删除机制。原任务列表界面未修改。

## 归档与最终检查
OpenSpec正常同步并归档至2026-10-24-make-comments-append-only；openspec validate --all --strict --no-interactive为60项全部通过、0失败。临时MySQL容器及其匿名数据卷已清理，测试生成的标签预览图片已清理。
