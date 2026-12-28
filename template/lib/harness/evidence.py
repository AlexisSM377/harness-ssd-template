"""Cruza la trazabilidad con casos de la suite completa sobre el candidato actual."""
from collections import defaultdict
from functools import lru_cache
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile

sys.dont_write_bytecode = True

MODE = os.environ.get('HARNESS_EVIDENCE') or 'auto'
REQ = re.compile(r'\s*[-*]\s*\*\*(R[0-9]+)(?![0-9])')
DECISION = re.compile(r'\s*[-*]\s+\[([xX ])\]\s+(D[0-9]+)\b(.*)')


def require(condition, message):
    if not condition:
        raise ValueError(message)


def spec(feature):
    name = Path(feature)
    require(not name.is_absolute() and '..' not in name.parts, 'ruta de feature inválida')
    path = Path('specs') / name / 'requirements.md'
    text = path.read_text(encoding='utf8')
    front = text.split('\n---', 1)[0] if text.startswith('---\n') else ''
    setting = re.findall(r'^evidence:[ \t]*([^#\n]*)', front, re.M)
    require(not setting or (len(setting) == 1 and setting[0].strip() == 'strict'),
            f'{path}: usa evidence: strict o elimina ese campo')
    return text.splitlines(), MODE == 'strict' or bool(setting)


def remember(seen, key, number, path):
    require(key not in seen, f'{path}: {key} repetido en líneas {seen.get(key)} y {number}')
    seen[key] = number


def decide(lines, ids, path):
    seen = {}
    for number, line in enumerate(lines, 1):
        m = DECISION.fullmatch(line)
        if not m:
            continue
        checked, code, fields = m.groups()
        remember(seen, code, number, path)
        parts = [p.strip() for p in fields.split('|')]
        ref = re.fullmatch(r'\((R[0-9]+)\)', parts[0])
        require(ref and ref[1] in ids, f'{path}:{number} {code} sin requisito válido')
        require(checked != ' ' and len(parts) == 4 and
                all(s and s.lower() not in ('pendiente', '?', '...') for s in parts[1:]),
                f'{path}:{number} decisión {code} pendiente para {ref[1]}')


def git(*args, env=None):
    return subprocess.check_output(['git', '--literal-pathspecs', *args], text=True, env=env,
                                   stderr=subprocess.DEVNULL, stdin=subprocess.DEVNULL).strip()


def candidate_parents():
    yield 'HEAD'
    # team-delivery prueba el índice fusionado antes de grabar el commit.
    # Una dependencia puede llegar por el otro padre. No aceptar refs ajenas.
    merge = Path(git('rev-parse', '--git-path', 'MERGE_HEAD'))
    if merge.is_file() and not merge.is_symlink():
        for oid in merge.read_text(encoding='ascii').splitlines():
            if re.fullmatch(r'[a-f0-9]{40}(?:[a-f0-9]{24})?', oid):
                yield oid


@lru_cache(maxsize=256)
def implementation(ref):
    try:
        commit = git('rev-parse', '--verify', '--end-of-options', ref + '^{commit}')
        require(commit.startswith(ref.lower()), f'commit inválido {ref}')
        for parent in candidate_parents():
            try:
                git('merge-base', '--is-ancestor', commit, parent)
                return commit
            except subprocess.CalledProcessError as exc:
                if exc.returncode != 1:
                    raise
    except subprocess.CalledProcessError as exc:
        raise ValueError(f'commit {ref} ausente. Comprueba el historial completo') from exc
    raise ValueError(f'commit {ref} ajeno a la historia del candidato')


def archived(feature):
    """No exigir a un cierre sin migrar referencias antiguas ya irrecuperables."""
    try:
        features = json.loads(git('show', 'HEAD:./feature_list.json'))
        if not any(f.get('name') == feature and f.get('status') == 'done' for f in features):
            return False
        files = [f'specs/{feature}/{doc}.md' for doc in ('requirements', 'traceability')]
        git('ls-files', '--error-unmatch', '--', *files)
        git('diff', '--quiet', 'HEAD', '--', *files)
        return True
    except (ValueError, AttributeError, subprocess.CalledProcessError):
        return False


def references(feature, rows, strict):
    """Una fila por requisito. Un informe completo acredita todos los casos de esa fila."""
    if not strict:
        if MODE == 'legacy' or not shutil.which('git'):
            return []
        try:
            git('rev-parse', '--verify', 'HEAD')
        except subprocess.CalledProcessError:
            return []
    links = []
    for rid, (tests, revision) in rows.items():
        ref = revision.split()[0].strip('`')
        modern = re.fullmatch('[0-9a-fA-F]{7,64}', ref)
        where = f'{feature}/{rid}'
        if not strict and not modern:
            continue
        require(modern, f'{where}: se necesita el hash del commit, con 7 caracteres como mínimo')
        commit = implementation(ref)
        for expr in tests.split(';'):
            rel, _, case = expr.strip().strip('`').partition('::')
            path = Path(rel)
            require(rel and not path.is_absolute() and '..' not in path.parts and
                    path.is_file() and path.resolve() == Path.cwd()/path,
                    f'{where}: no existe un archivo de prueba regular en {rel}')
            require(case.strip() and case.strip().lower() != 'pendiente',
                    f'{where}: falta el nombre de caso en {expr}')
            try:
                git('ls-files', '--error-unmatch', '--', str(path))
            except subprocess.CalledProcessError as exc:
                raise ValueError(f'{where}: prueba sin versionar {path}') from exc
            links.append((where, commit, str(path), case.strip()))
    return links


def validate(feature, state, checked=False):
    lines, strict = spec(feature)
    folder = Path('specs') / feature
    trace = folder / 'traceability.md'
    requirements, ids, rows = {}, {}, {}
    for n, line in enumerate(lines, 1):
        m = REQ.match(line)
        if m:
            remember(requirements, m[1], n, folder/'requirements.md')
    decide(lines, requirements, folder/'requirements.md')
    if trace.is_file():
        for n, line in enumerate(trace.read_text(encoding='utf8').splitlines(), 1):
            if not re.match(r'^\s*\|\s*R[0-9]+\s*\|', line):
                continue
            rid, tests, revision = [s.strip() for s in (line.split('|') + ['', ''])[1:4]]
            remember(ids, rid, n, trace)
            rows[rid] = tests, revision
    missing, extra = sorted(requirements.keys() - rows.keys()), sorted(rows.keys() - requirements.keys())
    mismatch = (' Sin fila: ' + ' '.join(missing) + '.' if missing else '')
    mismatch += (' Filas sin requisito en la spec: ' + ' '.join(extra) + '.' if extra else '')
    if state != 'done':
        if not requirements or mismatch:
            reason = 'no contiene requisitos R<n>' if not requirements else 'no cuadra con la spec'
            print(f"Aviso, feature '{feature}': {trace} {reason} y no se podrá cerrar.{mismatch}",
                  file=sys.stderr)
        return []
    require(trace.is_file(), f'falta {trace}')
    require(requirements, f'{folder}/requirements.md no contiene requisitos R<n>')
    require(not mismatch, f'{trace} debe tener exactamente una fila por cada requisito.{mismatch}')
    for rid, row in rows.items():
        require(all(s and s.lower() != 'pendiente' for s in row),
                f'{trace} tiene filas incompletas, test o commit pendiente para {rid}')
    try:
        links = references(feature, rows, strict)
    except ValueError as exc:
        if strict or not archived(feature):
            raise
        print(f'{feature}: histórico sin evidencia importada · sin verificar · {exc}', file=sys.stderr)
        return []
    if not checked:
        message = ('falta contrastar la suite completa con el candidato' if strict else
                   'histórico sin evidencia importada')
        print(f'{feature}: sin verificar · {message}', file=sys.stderr)
    return links


def required():
    features = json.loads(Path('feature_list.json').read_text(encoding='utf8'))
    return [f['name'] for f in features if f.get('status') == 'done' and spec(f['name'])[1]]


def candidate():
    """Calcula el árbol de Git sin modificar el índice ni añadir objetos al proyecto."""
    index = Path(git('rev-parse', '--git-path', 'index'))
    objects = Path(git('rev-parse', '--git-path', 'objects')).resolve()
    with tempfile.TemporaryDirectory(prefix='harness-evidencia-') as tmp:
        tmp = Path(tmp)
        (tmp/'objects').mkdir()
        if index.exists():
            shutil.copy2(index, tmp/'index')
        alternates = os.pathsep.join(filter(None, (str(objects), os.getenv('GIT_ALTERNATE_OBJECT_DIRECTORIES'))))
        env = dict(os.environ, GIT_INDEX_FILE=str(tmp/'index'), GIT_OBJECT_DIRECTORY=str(tmp/'objects'),
                   GIT_ALTERNATE_OBJECT_DIRECTORIES=alternates)
        # git --literal-pathspecs no interpreta :/. Usar una ruta absoluta al repositorio.
        git('add', '-A', '--', git('rev-parse', '--show-toplevel'), env=env)
        return git('write-tree', env=env)


def cases(fmt, raw, reports):
    """El validador general ya comprobó el plan y los contadores de este informe."""
    if fmt == 'junit':
        root = reports.xml(raw)
        reports.junit_cases(root)
        for item in root.iter('testcase'):
            skipped = (item.find('skipped') is not None or
                       item.get('status', '').lower() in ('skipped', 'disabled', 'notrun') or
                       item.get('result', '').lower() == 'skipped')
            yield item.get('file'), item.get('name'), not skipped
    elif fmt == 'tap':
        for line in raw.decode('utf8').splitlines():
            match = re.match(r'^ok\s+[0-9]+\s+(?:-\s+)?(.+)', line)
            if match:
                parts = re.split(r'#\s*(?:todo|skip)(?:\s|$)', match[1], flags=re.I)
                yield None, parts[0].strip(), len(parts) == 1
    elif fmt == 'jest':
        for suite in json.loads(raw)['testResults']:
            for item in suite['assertionResults']:
                yield suite.get('name'), item.get('fullName') or item.get('title'), item['status'] == 'passed'
    elif fmt == 'go-json':
        for _, case, result in reports.go_cases(raw):
            yield None, case, result == 'pass'
    elif fmt == 'trx':
        reports.trx(raw)
        for item in reports.xml(raw).find('Results'):
            yield None, item.get('testName'), item.get('outcome') == 'Passed'
    else:
        raise ValueError('formato sin adaptador de evidencia')


def verify(tree, fmt, report):
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    import reports
    names = required()
    require(names and tree == candidate(), 'el árbol del candidato cambió durante las pruebas')
    file = Path(report)
    require(file.is_file() and not file.is_symlink() and file.stat().st_size <= reports.report_limit(),
            'no se puede acreditar el informe o supera el límite de tamaño')
    observed = defaultdict(list)
    try:
        for source, case, passed in cases(fmt, file.read_bytes(), reports):
            observed[case].append((Path(source).resolve() if source else None, passed))
    except reports.REPORT_ERRORS as exc:
        raise ValueError('no se pudo leer el informe de casos') from exc
    accepted, origins = [], {}
    for name in names:
        for rid, commit, path, case in validate(name, 'done', checked=True):
            matching = [ok for src, ok in observed[case] if src is None or src == Path.cwd()/path]
            require(matching == [True], f'{rid} · {path}::{case} ausente, ambiguo o sin aprobar')
            if any(src is None for src, _ in observed[case]):
                require(len(observed[case]) == 1 and origins.setdefault(case, path) == path,
                        f'{rid} · {case} tiene un origen ambiguo')
            accepted.append(f'{rid} {commit[:12]} {path}::{case}')
    print(f'Evidencia de {len(accepted)} casos · árbol {tree} · {fmt}')
    for ref in accepted:
        print('  PASS', ref)


def main(args):
    require(MODE in ('auto', 'legacy', 'strict'), 'HARNESS_EVIDENCE debe ser auto, legacy o strict')
    if args[0] == 'gate':
        validate(*args[1:])
    elif args == ['begin']:
        if required():
            print(candidate())
    elif args[0] == 'verify':
        verify(*args[1:])
    else:
        raise ValueError('operación de evidencia inválida')


if __name__ == '__main__':
    try:
        main(sys.argv[1:])
    except subprocess.CalledProcessError:
        sys.exit('Evidencia sin verificar. Se necesita un repositorio Git con un árbol legible.')
    except (ValueError, TypeError, KeyError, OSError, IndexError, AttributeError) as exc:
        sys.exit(f'Evidencia sin verificar. {exc}')
