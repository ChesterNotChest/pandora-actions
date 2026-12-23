#!/usr/bin/env python3
"""Validate security/sql-review.json against the authoritative SQL review inventory."""
from __future__ import annotations
import argparse, json, re, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MANIFEST = ROOT / "security" / "sql-review.json"
ENUMS = {
    "symbolKind": {"method", "field"},
    "queryKind": {"JPQL", "nativeSQL", "service-fragment", "JPQL-fragment"},
    "bindingForm": {"named-parameters", "positional-parameters", "fixed-query"},
}
FIELDS = {"id", "endpoint", "file", "symbolKind", "symbol", "signature",
          "queryKind", "bindingForm", "requiredTokens", "forbiddenPatterns"}

# Authoritative minimum inventory: JSON entries must match this key set exactly and
# must include at least every required/forbidden token declared here.
AUTHORITATIVE = [
 dict(id='SQL-01',endpoint='GET /api/tasks',file='pandora_server/src/com/pandora/server/services/TaskModule/TaskOperations.java',symbolKind='method',symbol='list',signature='(long,Collection,String,Instant,Instant,boolean,Long,boolean,boolean,Long,Long,int,int)',queryKind='service-fragment',bindingForm='fixed-query',requiredTokens=['normalizeKeyword(keyword)','repository.findSummaryRowsFiltered(','PageRequest.of(page, size)'],forbiddenPatterns=['${','PageRequest.of(page, size,']),
 dict(id='SQL-01',endpoint='GET /api/tasks',file='pandora_server/src/com/pandora/server/repositories/TaskRepository/TaskRepository.java',symbolKind='method',symbol='findSummaryRowsFiltered',signature='(Collection,TaskStatus,String,boolean,Collection,Instant,Instant,Instant,Instant,boolean,boolean,boolean,boolean,boolean,Integer,Collection,Long,boolean,boolean,Long,boolean,boolean,Integer,Long,Long,boolean,Long,Pageable)',queryKind='JPQL',bindingForm='named-parameters',requiredTokens=['@Query(value = LIST_SELECT + FILTER + FILTERED','@Param("keyword") String keyword','@Param("associatedOnly") boolean associatedOnly'],forbiddenPatterns=['${']),
 dict(id='SQL-01',endpoint='GET /api/tasks',file='pandora_server/src/com/pandora/server/repositories/TaskRepository/TaskRepository.java',symbolKind='field',symbol='KEYWORD_FILTER',signature='(field)',queryKind='JPQL-fragment',bindingForm='named-parameters',requiredTokens=['LOCATE(LOWER(:keyword)',':searchPeople = true AND u.id IN :searchUserIds'],forbiddenPatterns=['${']),
 dict(id='SQL-02',endpoint='GET /api/customers',file='pandora_server/src/com/pandora/server/services/CustomerModule/CustomerOperations.java',symbolKind='method',symbol='likePattern',signature='(String)',queryKind='service-fragment',bindingForm='fixed-query',requiredTokens=['.replace("!", "!!")','.replace("%", "!%")','.replace("_", "!_")'],forbiddenPatterns=['${']),
 dict(id='SQL-02',endpoint='GET /api/customers',file='pandora_server/src/com/pandora/server/services/CustomerModule/CustomerOperations.java',symbolKind='method',symbol='page',signature='(PermissionEvaluator.UserFact,String,int,int)',queryKind='service-fragment',bindingForm='fixed-query',requiredTokens=['likePattern(keyword)','PageRequest.of(page, size)','countSearch(pattern, visibleUser, now, null)','searchPage(pattern, visibleUser, now,'],forbiddenPatterns=['${','PageRequest.of(page, size,']),
 dict(id='SQL-02',endpoint='GET /api/customers',file='pandora_server/src/com/pandora/server/repositories/CustomerRepository/CustomerRepository.java',symbolKind='method',symbol='searchPage',signature='(String,Long,Instant,Pageable)',queryKind='JPQL',bindingForm='named-parameters',requiredTokens=["c.name like :pattern escape '!'",':pattern is null',':visibleUserId is null','cu.revokeAt is null or :now < cu.revokeAt'],forbiddenPatterns=['${']),
 dict(id='SQL-02',endpoint='GET /api/customers',file='pandora_server/src/com/pandora/server/repositories/CustomerRepository/CustomerRepository.java',symbolKind='method',symbol='countSearch',signature='(String,Long,Instant,CustomerType)',queryKind='JPQL',bindingForm='named-parameters',requiredTokens=["c.name like :pattern escape '!'",':pattern is null',':customerType is null or c.customerType = :customerType',':visibleUserId is null','cu.revokeAt is null or :now < cu.revokeAt'],forbiddenPatterns=['${']),
 dict(id='SQL-03',endpoint='GET /api/tasks',file='pandora_server/src/com/pandora/server/services/TaskModule/TaskOperations.java',symbolKind='method',symbol='list',signature='(long,Collection,String,Instant,Instant,boolean,Long,boolean,boolean,Long,Long,int,int)',queryKind='service-fragment',bindingForm='fixed-query',requiredTokens=['PageRequest.of(page, size)'],forbiddenPatterns=['${','PageRequest.of(page, size,']),
 dict(id='SQL-03',endpoint='GET /api/customers',file='pandora_server/src/com/pandora/server/services/CustomerModule/CustomerOperations.java',symbolKind='method',symbol='page',signature='(PermissionEvaluator.UserFact,String,int,int)',queryKind='service-fragment',bindingForm='fixed-query',requiredTokens=['PageRequest.of(page, size)'],forbiddenPatterns=['${','PageRequest.of(page, size,']),
]

def key(e):
    return (e.get("id"), e.get("file"), e.get("symbolKind"), e.get("symbol"), e.get("signature"))

def fail(msg):
    print("FAIL: " + msg, file=sys.stderr)
    return 1

def schema_error(msg):
    print("SCHEMA: " + msg, file=sys.stderr)
    return 1

def strip_strings(text):
    out=[]; i=0; quote=None
    while i < len(text):
        c=text[i]
        if quote:
            if c=='\\' and quote=='"': i+=2; continue
            if c==quote: quote=None
            out.append(' ')
        elif c in ('"', "'"):
            quote=c; out.append(' ')
        else:
            out.append(c)
        i+=1
    return ''.join(out)

def find_annotated_start(lines, idx):
    start=idx
    j=idx-1
    while j>=0:
        t=lines[j].strip()
        if t=='' or t.endswith(';') or t.endswith('}'):
            break
        if t.startswith('@'):
            start=j
            break
        j-=1
    return start

def extract_method(file_text, symbol):
    lines=file_text.splitlines(keepends=True)
    sig_re=re.compile(r'(?m)^\s*(?:public|protected|private|static|final|synchronized|abstract|native|default|\s)*[\w<>,.\[\]? ]+\s+'+re.escape(symbol)+r'\s*\(')
    matches=[]
    for m in sig_re.finditer(file_text):
        pos=file_text.find('(', m.start())
        depth=0; quote=None; i=pos
        while i < len(file_text):
            c=file_text[i]
            if quote:
                if c=='\\' and quote=='"': i+=2; continue
                if c==quote: quote=None
            elif c=='"': quote=c
            elif c=='(': depth+=1
            elif c==')':
                depth-=1
                if depth==0: break
            i+=1
        params=file_text[pos+1:i]
        after=i+1
        rest=file_text[after:]
        brace=rest.find('{'); semi=rest.find(';')
        if brace!=-1 and (semi==-1 or brace<semi):
            depth=0; j=after+brace; quote=None
            while j < len(file_text):
                c=file_text[j]
                if quote:
                    if c=='\\' and quote=='"': j+=2; continue
                    if c==quote: quote=None
                elif c in ('"',"'"): quote=c
                elif c=='{': depth+=1
                elif c=='}':
                    depth-=1
                    if depth==0: end=j+1; break
                j+=1
            else: end=len(file_text)
        else:
            end=after+(semi+1 if semi!=-1 else 0)
        line_no=file_text.count('\n',0,m.start())+1
        matches.append((m.start(),end,params,line_no))
    return matches,lines

def normalize_param(p):
    p=re.sub(r'@\w+(?:\s*\([^)]*\))?', ' ', p)
    p=re.sub(r'\bfinal\b',' ',p).strip()
    p=re.sub(r'@\w+',' ',p).strip()
    if not p: return ''
    # remove trailing parameter name if two+ tokens; type may have generics/FQN
    tokens=p.rsplit(None,1)
    if len(tokens)==2: p=tokens[0]
    p=re.sub(r'\s+','',p)
    # strip generic arguments
    while '<' in p:
        start=p.find('<'); depth=0; end=None
        for k in range(start,len(p)):
            if p[k]=='<': depth+=1
            elif p[k]=='>':
                depth-=1
                if depth==0: end=k; break
        if end is None: break
        p=p[:start]+p[end+1:]
    # FQN -> simple name for capitalized types
    p=re.sub(r'(?<![A-Za-z0-9_])(?:[a-z_][A-Za-z0-9_]*\.)+([A-Z][A-Za-z0-9_]*)', r'\1', p)
    p=re.sub(r'\.\.\.', '[]', p)
    return p

def signature_of(params):
    parts=[]; depth_angle=0; depth_paren=0; current=[]; quote=None
    for c in params:
        if quote:
            current.append(c)
            if c==quote: quote=None
            continue
        if c in ('"',"'"):
            quote=c; current.append(c); continue
        if c=='(': depth_paren+=1
        elif c==')': depth_paren-=1
        elif c=='<' and depth_paren==0: depth_angle+=1
        elif c=='>' and depth_paren==0 and depth_angle>0: depth_angle-=1
        if c==',' and depth_paren==0 and depth_angle==0:
            parts.append(''.join(current)); current=[]; continue
        current.append(c)
    if ''.join(current).strip(): parts.append(''.join(current))
    return '(' + ','.join(normalize_param(x) for x in parts if normalize_param(x)) + ')'

def extract_field(file_text, symbol):
    lines=file_text.splitlines(keepends=True)
    pattern=re.compile(r'(?m)^\s*(?:public|protected|private)?\s*(?:static\s+)?(?:final\s+)?String\s+'+re.escape(symbol)+r'\s*=')
    matches=[]
    for m in pattern.finditer(file_text):
        semi=file_text.find(';',m.end())
        end=semi+1 if semi!=-1 else len(file_text)
        line_no=file_text.count('\n',0,m.start())+1
        matches.append((m.start(),end,None,line_no))
    return matches,lines

def check_entry(entry, auth):
    # metadata must equal authoritative values
    for k in ("endpoint","queryKind","bindingForm"):
        if entry.get(k) != auth.get(k):
            return 1, f"{key(entry)}: {k} expected {auth.get(k)!r}, got {entry.get(k)!r}"
    for k in ("requiredTokens","forbiddenPatterns"):
        missing=[t for t in auth.get(k,[]) if t not in entry.get(k,[])]
        if missing:
            return 1, f"{key(entry)}: JSON {k} missing authoritative token(s): {missing}"
    rel=entry['file']
    path=(ROOT/rel).resolve()
    try:
        path.relative_to(ROOT.resolve())
    except ValueError:
        return 1, f"{key(entry)}: file escapes repository: {rel}"
    if not path.is_file():
        return 1, f"{key(entry)}: file missing: {rel}"
    text=path.read_text(encoding='utf-8')
    if entry['symbolKind']=='method':
        matches,lines=extract_method(text, entry['symbol'])
        matched=[m for m in matches if signature_of(m[2])==entry['signature']]
        if not matches:
            return 1, f"{key(entry)}: method symbol not found"
        if not matched:
            found=[signature_of(m[2]) for m in matches]
            return 1, f"{key(entry)}: no overload matches signature; found {found}"
        if len(matched)>1:
            return 1, f"{key(entry)}: ambiguous overloads: {len(matched)}"
        start,end,_,line_no=matched[0]
        ann_start=find_annotated_start(lines, text.count('\n',0,start))
        slice_start=sum(len(l) for l in lines[:ann_start])
        slice_text=text[slice_start:end]
    else:
        matches,lines=extract_field(text, entry['symbol'])
        if not matches:
            return 1, f"{key(entry)}: field symbol not found"
        if len(matches)>1:
            return 1, f"{key(entry)}: ambiguous field declarations: {len(matches)}"
        start,end,_,line_no=matches[0]
        slice_text=text[start:end]
        if entry['signature']!='(field)':
            return 1, f"{key(entry)}: field signature must be (field)"
    for token in entry['requiredTokens']:
        if token not in slice_text:
            return 1, f"{key(entry)}: required token missing: {token!r}"
    for token in entry['forbiddenPatterns']:
        if token in slice_text:
            return 1, f"{key(entry)}: forbidden token present: {token!r}"
    return 0, None

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--manifest', type=Path, default=MANIFEST)
    args=parser.parse_args()
    try:
        raw=args.manifest.read_text(encoding='utf-8')
    except OSError as exc:
        print(f"FAIL: manifest unreadable: {exc}", file=sys.stderr); return 2
    try:
        data=json.loads(raw)
    except json.JSONDecodeError as exc:
        print(f"FAIL: manifest JSON parse error: {exc}", file=sys.stderr); return 2
    if not isinstance(data,dict) or data.get('version')!=1 or not isinstance(data.get('entries'),list):
        return schema_error("top-level must be {version:1, entries:[]}")
    entries=data['entries']
    auth_by_key={key(e):e for e in AUTHORITATIVE}
    json_by_key={}
    for e in entries:
        if not isinstance(e,dict) or set(e.keys())!=FIELDS:
            return schema_error(f"entry keys must be {sorted(FIELDS)}")
        if e['symbolKind'] not in ENUMS['symbolKind'] or e['queryKind'] not in ENUMS['queryKind'] or e['bindingForm'] not in ENUMS['bindingForm']:
            return schema_error(f"invalid enum value in {key(e)}")
        for k in ('id','endpoint','file','symbolKind','symbol','signature','queryKind','bindingForm'):
            if not isinstance(e[k],str) or not e[k].strip():
                return schema_error(f"field {k} must be non-empty string")
        for k in ('requiredTokens','forbiddenPatterns'):
            if not isinstance(e[k],list) or not e[k] or not all(isinstance(t,str) and t for t in e[k]):
                return schema_error(f"{k} must be non-empty array of non-empty strings")
        k=key(e)
        if k in json_by_key:
            return fail(f"duplicate entry key {k}")
        json_by_key[k]=e
    if set(json_by_key)!=set(auth_by_key):
        missing=set(auth_by_key)-set(json_by_key); extra=set(json_by_key)-set(auth_by_key)
        return fail(f"entry key set mismatch; missing={sorted(missing)} extra={sorted(extra)}")
    for k,auth in auth_by_key.items():
        rc,msg=check_entry(json_by_key[k],auth)
        if rc: return fail(msg)
    print(f"OK: {len(entries)} SQL review entries verified")
    return 0

if __name__=='__main__':
    raise SystemExit(main())
