# 验证记录

## 本地

| 项 | 命令 | 结果 |
|---|---|---|
| 变更校验 | `openspec validate journal-edit-within-24h --strict` | 通过 |
| 前端日志 | `flutter test test/field/journal` | 238 项全部通过 |
| 前端格式 | `dart format --output=none --set-exit-if-changed lib test tool` | 通过 |
| 服务端编译 | `./mvnw -o -DskipTests test-compile` | 通过 |

## CI

| 作业 | 结果 |
|---|---|
| PR format | 通过 |
| specs | 待本提交运行 |
| backend | 待本提交运行（MySQL 用例依赖 CI 数据库） |
| frontend / contract | 待本提交运行 |
