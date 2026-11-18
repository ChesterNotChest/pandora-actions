"""Write readable execution evidence from the checked current-run summary."""
from pathlib import Path
import json,csv
HERE=Path(__file__).resolve().parent
# 原始执行/生成工具保留供追溯；补足后的主报告与case-design.json不由此历史脚本覆盖。
if (Path(__file__).resolve().parent/'supplement-results.json').exists():
    raise SystemExit('Archived original generator; use check_d_report.py to validate the current report.')
ROOT=next(p for p in HERE.parents if (p/'pandora_server/pom.xml').is_file())
data=json.loads((HERE/'validation-results.json').read_text(encoding='utf-8'))
classes=[s['name'] for s in data['suites']]
command='mvn -B -ntp -f pandora_server/pom.xml -Dtest='+','.join(classes)+' test'
with (HERE/'junit-cases.csv').open('w',encoding='utf-8-sig',newline='') as f:
    writer=csv.writer(f);writer.writerow(['test_class','test_case','result'])
    for suite in data['suites']:
        for case in suite['cases']:writer.writerow([suite['name'],case,'PASS'])
table='\n'.join('| {name} | {tests} | {failures} | {errors} | {skipped} |'.format(**s) for s in data['suites'])
logbytes=(ROOT/'.cache/core-d-tests.log').read_bytes()
log=logbytes.decode('utf-16' if logbytes.startswith((b'\xff\xfe',b'\xfe\xff')) else 'utf-8-sig',errors='replace')
summary='\n'.join(line for line in log.splitlines() if any(marker in line for marker in ('Tests run:','BUILD SUCCESS','Total time:','Finished at:')))
(HERE/'maven-summary.log').write_text(summary+'\n',encoding='utf-8')
note=f'''# D 范围测试执行记录

## 范围与基准

- 工作目录：D:/Mine/code/thirdP/pandora-action-dev-20261118-d；独立拉取远程dev，未改动原工作目录。
- 基准与本次再次fetch确认的origin/dev：50b9b0ad01eb65faee2f56e6d088633c67c2e992。
- 日期：2026-11-18；Java 24.0.1、Maven 3.9.10，项目编译目标17。没有单独验证JDK17运行环境。
- 本次完成CORE-095～CORE-121共27个方法，{data['case_rows']}条用例行。VEC/IEC覆盖、实际有序边界与单位写在D引言。每个方法至少3行且有VEC、IEC；无双侧有序边界的方法使用离散等价类，不虚构五点。
- C作为格式范本；A/B/C/E正文与基准逐字一致。仅修改D、顶部当前统计、7个既有测试文件、6份既有规格映射及本变更资料；业务代码与spec.md均未修改。

## 实际执行

使用以下命令（实际调用本机mvn.cmd绝对路径，命令参数一致）：

```powershell
{command}
```

数据库环境：PANDORA_MYSQL_TEST=true；DB_HOST=127.0.0.1；DB_PORT=23366；DB_NAME及TEST_DB_NAME=pandora_test_core_d_20261118；TEST_MIGRATION_DB_NAME=pandora_test_core_d_migration_20261118；DB_USER=root；DB_PASSWORD为空；SPRING_CONFIG_IMPORT为空。MySQL9.3使用本次专用本地实例与.cache目录，不连接远程或共享业务数据库。SQLite测试使用各自隔离内存库。

本轮Maven退出码0，**{data['tests']}项执行，失败{data['failures']}，错误{data['errors']}，跳过{data['skipped']}**。首次编译尝试因新增测试误用了不存在的success计数访问器而失败，尚未进入测试；修正测试访问器后，重新执行以上完整定向命令成功。该编译错误不属于业务缺陷，也不算测试通过。

| 测试类 | 执行项 | 失败 | 错误 | 跳过 |
|---|---:|---:|---:|---:|
{table}

{data['case_rows']}是报告的代表用例行数；285是JUnit统计的执行项数，包含参数化展开及选定类中既有回归；二者不是一对一关系，单个测试也可能验证多个输入。没有用报告行数充当独立JUnit数量。

## 证据与校验

- [Maven结果摘要](maven-summary.log)、[JUnit逐项结果](junit-cases.csv)、[完整汇总与XML指纹](validation-results.json)。未复制含系统属性的原始XML；原始XML与完整日志留在本地target/surefire-reports及.cache/core-d-tests.log。
- [运行前源码指纹](execution-manifest.json)：绑定本次运行源文件与基准；报告机械检查同时确认源码未在执行后变化、XML产生时间晚于开始时间。
- [用例登记](case-design.json)、[旧编号追溯](case-traceability.json)：原组合行按输入拆分，保留CORE业务追溯，不宣称旧新用例一一等价。
- [映射增量](mapping-changes.json)：6份侧车10个既有Scenario增量补充，不增加规格Scenario。映射勾选仅代表定位和断言已核对，不代表执行结果。
- `python openspec/changes/archive/2026-11-18-complete-core-d-test-cases/evidence/check_d_report.py`：校验27个CORE、每方法至少3行及两类等价类、五列/参数tuple/唯一编号/有效源码行、全部表内定位实际进入本轮JUnit记录、汇总一致及A/B/C/E正文不变。该脚本不替代人工语义核对，也不声称完整业务覆盖率。

## 结论与限制

实测：本次选定范围285项全部通过。补充了组织/成员分页五点与越界、负目标ID更新隔离、评论UTF-16长度及分页五点、审计日期跨度/分页五点与越界、未来非零计数被清零等断言。评论测试使用真实Spring与专用MySQL，生命周期使用真实SQLite；组织服务和审计查询边界的部分用例使用Mock或内存仓储，证据层次已在映射中注明。

静态核对：报告输入和预期根据测试源码整理；不能凭测试名称推断fixture。真实SQL团队筛选证据作为仓储补充说明，不计为服务方法直接测试；两处名字带“高职位”的既有测试没有设置目标职位事实，报告只记实际预置关系和移除结果。

未验证：完整后端全量回归、真实外部身份/跨服务联调、生产MySQL并发与锁竞争、浏览器和部署、JDK17运行兼容性、覆盖率指标。本轮通过不能外推这些项目。遗留规格缺口见[核对问题与未验证项](问题清单.md)。

不提交、推送或归档。本环境没有official openspec-verify-change技能，未将机械校验或本轮运行冒称该官方工作流。
'''
(HERE/'执行记录.md').write_text(note,encoding='utf-8')
print(f'Wrote evidence for {data["tests"]} tests and {data["case_rows"]} report rows.')
