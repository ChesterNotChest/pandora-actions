"""Mechanical report/evidence checks; semantic assertions require source review."""
from pathlib import Path
from collections import Counter
import hashlib,json,re,subprocess,xml.etree.ElementTree as ET
from datetime import datetime
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[3]
REPORT=ROOT/'openspec/后端核心业务测试用例报告.md'
text=REPORT.read_text(encoding='utf-8')
baseline=subprocess.check_output(['git','show','HEAD:openspec/后端核心业务测试用例报告.md'],cwd=ROOT).decode('utf-8').replace('\r\n','\n')
def section(s,letter):
    start=s.index(f'## {letter} ·')
    end=s.find('\n## ',start+1)
    return s[start:] if end<0 else s[start:end]
for letter in 'ABCE':
    assert section(text,letter)==section(baseline,letter),f'{letter} section changed'
d=section(text,'D')
rows=json.loads((HERE/'case-design.json').read_text(encoding='utf-8'))
counts=Counter(r['core'] for r in rows)
assert sorted(counts)==list(range(95,122)) and min(counts.values())>=3
assert len(set(r['case_id'] for r in rows))==len(rows)
assert len(re.findall(r'^\| TC-',d,re.M))==len(rows)
assert len(re.findall(r'^\| 编号字段 \| 类型 \| 输入 \(',d,re.M))==27
for forbidden in ('`','同上','不适用（无异常域）','| 通过 |'):
    assert forbidden not in d,forbidden
manifest=json.loads((HERE/'execution-manifest.json').read_text(encoding='utf-8'))
for source,digest in manifest['java_sources'].items():
    assert hashlib.sha256((ROOT/source).read_bytes()).hexdigest()==digest,f'stale execution: {source}'
for core in counts:
    assert {r['kind'] for r in rows if r['core']==core}=={'VEC','IEC'},core
suites=[];executed={}
for p in sorted((ROOT/'pandora_server/target/surefire-reports').glob('TEST-*.xml')):
    assert p.stat().st_mtime>=datetime.fromisoformat(manifest['started_utc']).timestamp(),f'stale JUnit XML {p}'
    root=ET.parse(p).getroot()
    names=[t.attrib['name'] for t in root.findall('testcase')]
    cls=root.attrib['name'].rsplit('.',1)[-1]
    executed[cls]=names
    suites.append(dict(name=cls,tests=int(root.attrib['tests']),failures=int(root.attrib['failures']),errors=int(root.attrib['errors']),skipped=int(root.attrib['skipped']),seconds=float(root.attrib['time']),xml_sha256=hashlib.sha256(p.read_bytes()).hexdigest(),cases=names))
for row in rows:
    assert row['kind'] in ('VEC','IEC') and row['input'].startswith('(')
    source=ROOT/row['source'];lines=source.read_text(encoding='utf-8').splitlines()
    assert re.search(r'\bvoid\s+'+row['test']+r'\s*\(',lines[row['line']-1]),row
    locator='../'+row['source']+f"#L{row['line']}"
    line=next(x for x in d.splitlines() if x.startswith('| '+row['case_id']+' |'))
    assert len(line.split('|'))==7,line
    assert f'[查看测试]({locator})' in line and row['input'] in line and row['expected'] in line,row
    cls=source.stem
    assert any(n==row['test'] or n.startswith(row['test']+'(') or n.startswith(row['test']+'[') for n in executed[cls]),f'unexecuted locator {cls}::{row["test"]}'
total=len(re.findall(r'^\| TC-',text,re.M))
assert f'D 部分现整理为 27 个方法、{len(rows)} 条用例行，全表共 {total} 条用例行' in text
result=dict(methods=len(counts),case_rows=len(rows),report_total_rows=total,preserved_sections=list('ABCE'),tests=sum(s['tests'] for s in suites),failures=sum(s['failures'] for s in suites),errors=sum(s['errors'] for s in suites),skipped=sum(s['skipped'] for s in suites),suites=suites,limits='机械校验仅验证结构、源码指纹、定位和本轮JUnit记录对应；输入语义与断言覆盖另经源码审阅，不以表格行数代替独立JUnit数量。')
assert len(suites)==11 and result['tests']==285
assert result['failures']==result['errors']==result['skipped']==0
(HERE/'validation-results.json').write_text(json.dumps(result,ensure_ascii=False,indent=2),encoding='utf-8')
print(json.dumps({k:v for k,v in result.items() if k!='suites'},ensure_ascii=False))
