"""Validación estricta de informes estructurados sin dependencias externas."""
import json
import os
from pathlib import Path
import re
import sys
import xml.etree.ElementTree as ET


def require(condition):
    if not condition:
        raise ValueError('informe incompleto o contradictorio')


def xml(raw):
    text = raw.decode('utf-8-sig')
    require('\x00' not in text and '<!DOCTYPE' not in text and '<!ENTITY' not in text)
    root = ET.fromstring(text)
    for elem in root.iter():
        elem.tag = elem.tag.split('}')[-1]
    return root


def totals(elem, **expected):
    for key, count in expected.items():
        if key in elem.attrib:
            number = elem.attrib[key]
            require(re.fullmatch('[0-9]+', number) and int(number) == count)


def junit(raw):
    def suite(node):
        require(node.tag in ('testsuite', 'testsuites'))
        passed = skipped = 0
        for child in node:
            if child.tag in ('testsuite', 'testsuites'):
                ok, omit = suite(child)
                passed += ok
                skipped += omit
            elif child.tag == 'testcase':
                require(node.tag == 'testsuite' and child.get('name', '').strip())
                require(child.get('status', 'run').lower() in
                        ('run', 'passed', 'success', 'skipped', 'disabled', 'notrun'))
                require(child.get('result', 'completed').lower() in ('completed', 'passed', 'skipped'))
                if (child.find('skipped') is not None or child.get('status', '').lower()
                        in ('skipped', 'disabled', 'notrun') or child.get('result', '').lower() == 'skipped'):
                    skipped += 1
                else:
                    passed += 1
            else:
                require(child.tag in ('properties', 'system-out', 'system-err'))
        totals(node, tests=passed + skipped, failures=0, errors=0, skipped=skipped)
        return passed, skipped

    root = xml(raw)
    require(not any(e.tag in ('failure', 'error', 'flakyFailure', 'rerunFailure')
                    for e in root.iter()))
    passed, skipped = suite(root)
    require(passed + skipped == sum(1 for _ in root.iter('testcase')))
    return passed


def trx(raw):
    root = xml(raw)
    require(root.tag == 'TestRun' and len(root.findall('ResultSummary')) == 1
            and len(root.findall('Results')) == 1)
    summary = root.find('ResultSummary')
    require(summary.get('outcome') in ('Completed', 'Passed') and len(summary.findall('Counters')) == 1)
    counters = summary.find('Counters')
    require({'total', 'passed', 'failed'} <= counters.attrib.keys())
    seen = set()
    passed = 0
    for result in root.find('Results'):
        require(result.tag == 'UnitTestResult' and result.get('testName', '').strip())
        key = result.get('executionId')
        require(key and key not in seen and result.find('InnerResults') is None)
        seen.add(key)
        require(result.get('outcome') in ('Passed', 'NotExecuted'))
        passed += result.get('outcome') == 'Passed'
    totals(counters, total=len(seen), executed=passed, passed=passed, notExecuted=len(seen)-passed,
           failed=0, error=0, timeout=0, aborted=0, inconclusive=0, disconnected=0,
           notRunnable=0, warning=0, inProgress=0, pending=0)
    return passed


def go_json(raw):
    packages, cases = {}, {}
    for line in raw.splitlines():
        event = json.loads(line)
        require(isinstance(event, dict))
        action, package, name = event.get('Action'), event.get('Package'), event.get('Test')
        require(isinstance(package, str) and package)
        require(action in ('start', 'run', 'pause', 'cont', 'output', 'bench', 'pass', 'skip'))
        if action == 'start':
            require(not name and package not in packages)
            packages[package] = 'start'
            continue
        require(packages.get(package) == 'start')
        if name is not None:
            require(isinstance(name, str) and name)
            key = (package, name)
            if action == 'run':
                require(key not in cases)
                cases[key] = 'run'
            elif action in ('pass', 'skip'):
                require(cases.get(key) == 'run')
                cases[key] = action
        elif action in ('pass', 'skip'):
            packages[package] = action
    require('start' not in packages.values() and 'run' not in cases.values())
    # Un único t.Run puede incluir varias barras sin eventos intermedios.
    parents = {(pkg, name[:pos]) for pkg, name in cases
               for pos, char in enumerate(name) if char == '/' and (pkg, name[:pos]) in cases}
    count = 0
    for key, result in cases.items():
        if result == 'pass':
            require(packages[key[0]] == 'pass')
            count += key not in parents
    return count


def cargo_junit(raw):
    """Libtest estable con --format pretty y sin color. Cada binario tiene su plan."""
    root = ET.Element('testsuites')
    suite = None
    passed = 0
    for line in raw.decode('utf-8').splitlines():
        if not line.strip():
            continue
        if suite is None:
            # Rustdoc añade los tiempos de los doctests combinados desde la edición 2024.
            if len(root) and re.fullmatch(
                    r'all doctests ran in [0-9]+\.[0-9]+s; merged doctests compilation took [0-9]+\.[0-9]+s',
                    line):
                continue
            match = re.fullmatch(r'running ([0-9]+) tests?', line)
            require(match)
            plan = int(match[1])
            suite = ET.SubElement(root, 'testsuite', name=f'cargo-{len(root)+1}')
            names = set()
            ok = skipped = 0
            continue
        case = re.fullmatch(r'test (.+?) \.\.\. (ok|ignored(?:, .*)?)', line)
        if case:
            name, status = case.groups()
            require(name.strip() and name not in names and len(names) < plan)
            names.add(name)
            test = ET.SubElement(suite, 'testcase', name=name, classname=suite.get('name'))
            if status == 'ok':
                ok += 1
            else:
                ET.SubElement(test, 'skipped')
                skipped += 1
            continue
        summary = re.fullmatch(
            r'test result: ok\. ([0-9]+) passed; 0 failed; ([0-9]+) ignored; '
            r'0 measured; 0 filtered out; finished in [0-9]+(?:\.[0-9]+)?s', line)
        require(summary and (int(summary[1]), int(summary[2])) == (ok, skipped))
        require(plan == ok + skipped)
        suite.attrib.update(tests=str(plan), skipped=str(skipped), failures='0', errors='0')
        passed += ok
        suite = None
    require(suite is None and passed > 0)
    return root


def write_junit(root):
    raw = ET.tostring(root, encoding='utf-8', xml_declaration=True)
    require(junit(raw) > 0)
    with Path(os.environ['HARNESS_TEST_REPORT']).open('xb') as target:
        target.write(raw)


def merge_junit(paths):
    require(len(paths) >= 2)
    root = ET.Element('testsuites')
    seen = set()
    for path in paths:
        source = Path(path)
        require(source.is_file() and not source.is_symlink())
        info = source.stat()
        key = (info.st_dev, info.st_ino)
        require(key not in seen)
        seen.add(key)
        raw = source.read_bytes()
        require(junit(raw) > 0)
        group = ET.SubElement(root, 'testsuites', name=source.stem)
        group.append(xml(raw))
    write_junit(root)


if __name__ == '__main__':
    try:
        if sys.argv[1] == 'cargo-junit':
            write_junit(cargo_junit(Path(sys.argv[2]).read_bytes()))
            sys.exit(0)
        if sys.argv[1] == 'merge-junit':
            merge_junit(sys.argv[2:])
            sys.exit(0)
        validator = {'junit': junit, 'trx': trx, 'go-json': go_json}[sys.argv[1]]
        count = validator(Path(sys.argv[2]).read_bytes())
        require(count > 0)
        print(count)
    except (ET.ParseError, ValueError, KeyError, OSError, RecursionError):
        sys.exit('Informe inválido, incompleto o sin casos aprobados')
