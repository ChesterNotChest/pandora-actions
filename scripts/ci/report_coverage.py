"""Read JaCoCo/LCOV reports. Coverage is informational; invalid reports fail."""
import argparse
import json
import os
from pathlib import Path
import xml.etree.ElementTree as ET


def metric(covered, total):
    if covered < 0 or total < covered or total <= 0:
        raise ValueError('invalid or empty coverage denominator')
    return {'covered': covered, 'total': total, 'percent': round(100 * covered / total, 2)}


def jacoco(path):
    root = ET.parse(path).getroot()
    counters = {c.attrib['type']: c.attrib for c in root.findall('counter')}
    if 'LINE' not in counters:
        raise ValueError('JaCoCo LINE counter missing')
    result = {}
    for name in ('LINE', 'BRANCH'):
        counter = counters.get(name)
        if counter is None:
            result[name.lower()] = None
            continue
        covered, missed = int(counter['covered']), int(counter['missed'])
        if missed < 0 or covered < 0:
            raise ValueError('negative JaCoCo counter')
        result[name.lower()] = metric(covered, covered + missed) if covered + missed else None
    if result['line'] is None:
        raise ValueError('JaCoCo has no measurable lines')
    return result


def generated(path):
    normalized = path.replace('\\', '/')
    return '/generated/' in '/' + normalized or normalized.endswith(('.g.dart', '.freezed.dart'))


def lcov(path):
    lines, branches = {}, {}
    source = None
    for raw in Path(path).read_text(encoding='utf-8').splitlines():
        if raw.startswith('SF:'):
            if source is not None:
                raise ValueError('unterminated LCOV record')
            source = raw[3:]
            if not source:
                raise ValueError('empty LCOV source')
        elif raw == 'end_of_record':
            source = None
        elif raw.startswith(('DA:', 'BRDA:')):
            if source is None:
                raise ValueError('LCOV counter without source')
            if generated(source):
                continue
            if raw.startswith('DA:'):
                values = raw[3:].split(',')
                number, hits = int(values[0]), int(values[1])
                if number <= 0 or hits < 0:
                    raise ValueError('invalid LCOV line')
                key = (source, number)
                lines[key] = lines.get(key, False) or hits > 0
            else:
                number, block, branch, hits = raw[5:].split(',')
                if int(number) <= 0 or (hits != '-' and int(hits) < 0):
                    raise ValueError('invalid LCOV branch')
                key = (source, number, block, branch)
                branches[key] = branches.get(key, False) or (hits != '-' and int(hits) > 0)
    if source is not None:
        raise ValueError('unterminated LCOV record')
    return {'line': metric(sum(lines.values()), len(lines)),
            'branch': metric(sum(branches.values()), len(branches)) if branches else None}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--jacoco', type=Path)
    parser.add_argument('--lcov', type=Path)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--baseline', type=Path, default=Path(__file__).with_name('coverage-baseline.json'))
    args = parser.parse_args()
    if not args.jacoco and not args.lcov:
        parser.error('provide --jacoco and/or --lcov')
    try:
        data = {}
        if args.jacoco:
            data['backend'] = jacoco(args.jacoco)
        if args.lcov:
            data['frontend'] = lcov(args.lcov)
        baseline = json.loads(args.baseline.read_text(encoding='utf-8')).get('coverage', {}) if args.baseline.exists() else {}
        rows = ['| Suite | Metric | Coverage | Baseline delta |', '| --- | --- | --- | --- |']
        for suite, counters in data.items():
            for kind, value in counters.items():
                previous = baseline.get(suite, {}).get(kind)
                delta = f"{value['percent'] - previous['percent']:+.2f} pp" if value and previous else 'not available'
                display = f"{value['covered']}/{value['total']} ({value['percent']:.2f}%)" if value else 'not collected'
                rows.append(f'| {suite} | {kind} | {display} | {delta} |')
        report = '\n'.join(rows) + '\n'
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(json.dumps(data, indent=2) + '\n', encoding='utf-8')
        print(report)
        if os.environ.get('GITHUB_STEP_SUMMARY'):
            with open(os.environ['GITHUB_STEP_SUMMARY'], 'a', encoding='utf-8') as handle:
                handle.write(report)
    except (OSError, ValueError, KeyError, IndexError, ET.ParseError) as exc:
        parser.exit(1, f'Coverage report invalid: {exc}\n')


if __name__ == '__main__':
    main()
