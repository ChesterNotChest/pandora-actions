"""Collect CI follow-up evidence without replacing the original D run."""
from pathlib import Path
import hashlib,json,re,subprocess,xml.etree.ElementTree as ET
from datetime import datetime
HERE=Path(__file__).resolve().parent
ROOT=next(p for p in HERE.parents if (p/'pandora_server/pom.xml').is_file())
BASE='cc7a5055a9e4cbae066b6226c0e8cb1d57e26852'
SOURCE='pandora_server/src/com/pandora/server/tests/TaskHistoryMysqlTest.java'
REPORT='openspec/后端核心业务测试用例报告.md'
def gitfile(path):return subprocess.check_output(['git','show',BASE+':'+path],cwd=ROOT).decode('utf-8').replace('\r\n','\n')
before=gitfile(REPORT)
after=(ROOT/REPORT).read_text(encoding='utf-8')
old='关键词长度为0时返回1个任务；长度分别为1、100、199、200时均无匹配任务，总数为0。'
new='创建前独立SQL统计全局任务数N及各关键词匹配基数；本用例创建“历史原文”和“无关目录夹具”两条任务；关键词长度为0时总数为N+2，长度1、100、199、200的x字符串总数精确等于各自基数，不假设已有匹配数为0。'
normalize=lambda text:re.sub(r'TaskHistoryMysqlTest.java#L\d+','TaskHistoryMysqlTest.java#L<source-line>',text)
assert normalize(after)==normalize(before.replace(old,new)),'unexpected report changes'
changed=subprocess.check_output(['git','diff',BASE,'--name-only','--','pandora_server/src/com/pandora/server'],cwd=ROOT).decode('utf-8').splitlines()
assert changed==[SOURCE],changed
def readlog(name):
    data=(ROOT/'.cache'/name).read_bytes()
    return data.decode('utf-16' if data.startswith((b'\xff\xfe',b'\xfe\xff')) else 'utf-8-sig',errors='replace')
def suite(path):
    root=ET.parse(path).getroot()
    return dict(name=root.attrib['name'],**{k:int(root.attrib[k]) for k in ('tests','failures','errors','skipped')},xml_sha256=hashlib.sha256(path.read_bytes()).hexdigest(),skipped_cases=[dict(name=c.attrib['name'],reason=c.find('skipped').attrib.get('message','')) for c in root.findall('testcase') if c.find('skipped') is not None])
scoped=suite(ROOT/'.cache/ci-history-after.xml')
assert scoped['tests']==20 and scoped['failures']==scoped['errors']==scoped['skipped']==0
full=[]
executed={}
log_start=datetime.fromisoformat((ROOT/'.cache/ci-backend-start-utc.txt').read_text().strip()).timestamp()
for p in sorted((ROOT/'pandora_server/target/surefire-reports').glob('TEST-*.xml')):
    assert p.stat().st_mtime>=log_start,p
    full.append(suite(p))
    tree=ET.parse(p).getroot()
    executed[tree.attrib['name'].rsplit('.',1)[-1]]=[case.attrib['name'] for case in tree.findall('testcase')]
totals={k:sum(s[k] for s in full) for k in ('tests','failures','errors','skipped')}
exit_code=int((ROOT/'.cache/ci-backend-full-exit.txt').read_text().strip())
assert exit_code==0 and totals['failures']==totals['errors']==0,totals
design=json.loads((ROOT/'openspec/changes/archive/2026-11-18-complete-core-d-test-cases/evidence/case-design.json').read_text(encoding='utf-8'))
for row in design:
    names=executed[Path(row['source']).stem]
    assert any(n==row['test'] or n.startswith(row['test']+'(') or n.startswith(row['test']+'[') for n in names),row
beforelog=readlog('ci-history-before.log')
assert 'expected: <1> but was: <9>' in beforelog and 'Tests run: 20, Failures: 1, Errors: 0, Skipped: 0' in beforelog
for name in ('ci-history-before.log','ci-history-after.log','ci-backend-intermediate-failed.log','ci-backend-full.log'):
    lines=readlog(name).splitlines()
    summary='\n'.join(l for l in lines if any(t in l for t in ('Tests run:','BUILD SUCCESS','BUILD FAILURE','Total time:','Finished at:','expected: <1> but was: <9>','expected: <0> but was: <3>')))
    (HERE/name.replace('.log','-summary.txt')).write_text(summary+'\n',encoding='utf-8')
result=dict(baseline=BASE,source=SOURCE,source_sha256=hashlib.sha256((ROOT/SOURCE).read_bytes()).hexdigest(),report_change='C TC-HISTORY-019 expected total and TaskHistoryMysqlTest source links only; A/B/D/E unchanged',d_report_locators_in_full_run=len(design),remote_failure=dict(run_id=44305556715,backend_job=134806070425,tests=1762,failures=1,errors=0,skipped=1,failure='historyPagingUsesDocumentedSizeAndKeywordBounds:136 expected1 actual15',quality_gate='downstream failure caused by backend'),local_before=dict(tests=20,failures=1,errors=0,skipped=0,failure='expected1 actual9'),local_scoped_after=scoped,local_full_after=dict(exit_code=exit_code,**totals,suites=full),environment=dict(java='24.0.1',maven='3.9.10',mysql='9.3',database='pandora_test_core_d_20261118',port=23366),limits='Original D 285-test evidence stays historical. CI uses Java17/MySQL8.4; remote rerun must be checked separately.')
(HERE/'results.json').write_text(json.dumps(result,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
print(json.dumps(dict(report_check='PASS',java_changes=changed,scoped_tests=20,full=totals,exit_code=exit_code),ensure_ascii=False))
