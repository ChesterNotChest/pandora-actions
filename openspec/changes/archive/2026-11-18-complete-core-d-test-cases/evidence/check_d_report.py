"""Check current case mappings against source and original/supplemental evidence."""
from pathlib import Path
from collections import Counter
import hashlib,json,re,subprocess

HERE=Path(__file__).resolve().parent
ROOT=next(p for p in HERE.parents if (p/'pandora_server/pom.xml').is_file())
report=ROOT/'openspec/后端核心业务测试用例报告.md'
text=report.read_text(encoding='utf8')
baseline=subprocess.check_output(['git','show','453c0124977dfac0ece26c58491f61819d831faf:openspec/后端核心业务测试用例报告.md'],cwd=ROOT).decode('utf8').replace('\r\n','\n')
def section(s,letter):
    start=s.index(f'## {letter} ·');end=s.find('\n## ',start+1)
    return s[start:] if end<0 else s[start:end]
for letter in 'ABCE':assert section(text,letter)==section(baseline,letter),f'{letter} changed'
rows=json.loads((HERE/'case-design.json').read_text(encoding='utf8'))
supp=json.loads((HERE/'supplement-results.json').read_text(encoding='utf8'))
original=json.loads((HERE/'validation-results.json').read_text(encoding='utf8'))
manifest=json.loads((HERE/'execution-manifest.json').read_text(encoding='utf8'))
fresh={s['name']:s['cases'] for s in supp['suites']}
old={s['name']:s['cases'] for s in original['suites']}
counts=Counter(r['core'] for r in rows)
assert sorted(counts)==list(range(95,122)) and min(counts.values())>=3
assert len(rows)==175 and len({r['case_id'] for r in rows})==175
d=section(text,'D')
assert len(re.findall(r'^\| TC-',d,re.M))==175
for r in rows:
    assert r['kind'] in ('VEC','IEC') and r['input'].startswith('(')
    source=ROOT/r['source'];lines=source.read_text(encoding='utf8').splitlines()
    assert re.search(r'\bvoid\s+'+re.escape(r['test'])+r'\s*\(',lines[r['line']-1]),r
    digest=hashlib.sha256(source.read_bytes()).hexdigest()
    assert digest==supp['java_sources'][r['source']],r['source']
    cls=source.stem
    executed=fresh.get(cls)
    if executed is None:
        assert digest==manifest['java_sources'][r['source']],f'Untested changed source: {source}'
        executed=old[cls]
    assert any(n==r['test'] or n.startswith(r['test']+'(') or n.startswith(r['test']+'[') for n in executed),r
    line=next(s for s in d.splitlines() if s.startswith('| '+r['case_id']+' |'))
    url='../'+r['source']+f"#L{r['line']}"
    assert len(line.split('|'))==7 and r['input'] in line and r['expected'] in line
    assert f'[输入数据]({url})' in line and f'[查看测试]({url})' in line
assert supp['tests']==sum(s['tests'] for s in supp['suites'])==136
assert all(s['failures']==s['errors']==s['skipped']==0 for s in supp['suites'])
assert all({r['kind'] for r in rows if r['core']==core}=={'VEC','IEC'} for core in counts)
result=dict(methods=27,case_rows=175,supplement_tests=136,baseline_tests=285,preserved_sections=list('ABCE'),scope='Original evidence retained for unchanged source; supplemental runs cover changed source. No full backend rerun claimed.')
(HERE/'supplement-validation.json').write_text(json.dumps(result,ensure_ascii=False,indent=2)+'\n',encoding='utf8')
print(json.dumps(result,ensure_ascii=False))
