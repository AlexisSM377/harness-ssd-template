"""Paquete de contexto por feature e índice del proyecto para agentes y Obsidian.

Solo lee archivos del proyecto. En lugar de copiar documentos, dice qué hay en
cada uno y en qué líneas, para que un agente abra la parte que necesita.
"""
import argparse
import ast
from datetime import date
import fnmatch
import json
import os
from pathlib import Path
import re
import subprocess
import sys

sys.dont_write_bytecode = True
ROLES = ('implementer', 'reviewer', 'spec_author')
INDEX = Path('docs/INDICE.md')
NOTES = Path('docs/notas')
GRAPH = Path(os.environ.get('GRAPHIFY_OUT') or 'graphify-out')/'graph.json'
# Qué consulta cada rol. El orden es el de utilidad.
DOCUMENTS = {
    'implementer': ('docs/architecture.md', 'docs/conventions.md', 'docs/product.md',
                    'docs/visual-direction.md', 'docs/security.md', 'docs/stack.md'),
    'reviewer': ('CHECKPOINTS.md', 'docs/security.md', 'docs/architecture.md',
                 'docs/conventions.md', 'docs/product.md', 'docs/visual-direction.md'),
    'spec_author': ('docs/specs.md', 'docs/product.md', 'docs/visual-direction.md',
                    'docs/architecture.md', 'docs/stack.md'),
}
UNDEFINED = ('pending', 'skipped', 'not-applicable')
STATES = ('in_progress', 'spec_ready', 'pending', 'done')


def read(path):
    try:
        return Path(path).read_text(encoding='utf8')
    except (OSError, UnicodeDecodeError):
        return ''


def size(path):
    return f'{max(1, round(Path(path).stat().st_size/1024))} KB'


def short(text, limit=220):
    text = ' '.join(str(text).split())
    return text if len(text) <= limit else text[:limit-1].rstrip()+'…'


def clean(value):
    value = value.strip()
    if value[:1] in ('"', "'"):
        end = value.find(value[0], 1)
        return value[1:end] if end > 0 else value[1:]
    return re.sub(r'(^|\s+)#.*$', '', value).strip('[] ')


def properties(text):
    """Propiedades simples del encabezado YAML, sin dependencias externas."""
    lines = text.split('\n')
    data = {}
    if lines[0].strip() != '---':
        return data
    key = ''
    for line in lines[1:]:
        if line.strip() == '---':
            return data
        item = re.match(r'\s*-\s+(.+)$', line)
        if item and key:
            data[key] = (data[key]+', ' if data[key] else '')+clean(item[1])
            continue
        match = re.match(r'([\w-]+):\s*(.*)$', line)
        if match:
            key = match[1]
            data[key] = clean(match[2])
    return {}


def many(value):
    parts = [part.strip(' "\'') for part in value.split(',')]
    return [part for part in parts if part]


def sections(text):
    """Apartados de segundo nivel con su primera y última línea."""
    found, fence = [], False
    lines = text.split('\n')
    for number, line in enumerate(lines, 1):
        if re.match(r'\s*(```|~~~)', line):
            fence = not fence
        elif not fence and line.startswith('## '):
            found.append([re.sub(r'[`*]', '', line[3:]).strip(), number, len(lines)])
    for current, following in zip(found, found[1:]):
        current[2] = following[1]-1
    return found


def outline(path, skip=()):
    return ' · '.join(f'{short(title, 48)} L{first}-{last}'
                      for title, first, last in sections(read(path))
                      if not (skip and title.lower().startswith(skip)))


def git(*args):
    try:
        result = subprocess.run(['git', *args], capture_output=True, text=True,
                                stdin=subprocess.DEVNULL)
    except (OSError, UnicodeDecodeError):
        return ''
    return result.stdout if result.returncode == 0 else ''


def features():
    data = json.loads(Path('feature_list.json').read_text(encoding='utf8'))
    if not isinstance(data, list) or any(not isinstance(item, dict) for item in data):
        raise ValueError
    return data


def requirements(text):
    """Cada requisito con sus líneas de continuación, tal como se aprobó."""
    found, current = [], None
    for line in text.split('\n'):
        if re.match(r'\s*[-*]\s+\*\*R[\w.-]*\d', line):
            current = [line.strip()]
            found.append(current)
        elif current is not None and re.match(r'\s+\S', line):
            current.append(line.rstrip())
        else:
            current = None
    return ['\n'.join(item) for item in found]


def trace(feature):
    for number, line in enumerate(read(f'specs/{feature}/traceability.md').splitlines(), 1):
        cells = [part.strip() for part in line.split('|')]
        if len(cells) >= 4 and not cells[0] and re.fullmatch(r'R[0-9]+', cells[1]):
            yield number, cells[1], cells[2], cells[3]


def covers(pattern, path):
    pattern = pattern.removeprefix('./').rstrip('/')
    path = path.removeprefix('./').rstrip('/')
    return (fnmatch.fnmatch(path, pattern) or path.startswith(pattern+'/')
            or pattern.startswith(path+'/'))


def notes(name=None, paths=(), changed=(), explain=False):
    """La vigencia y las sustituciones se aplican solo dentro del mismo alcance."""
    found = {}
    today = date.today()
    others = 0
    for path in sorted(NOTES.glob('*.md')) if NOTES.is_dir() else ():
        if path.name == 'README.md' or path.is_symlink():
            continue
        data = properties(read(path))
        summary = short(data.get('resumen') or path.stem.replace('-', ' '), 180)
        try:
            if data.get('vigente_hasta') and date.fromisoformat(data['vigente_hasta']) < today:
                continue
        except ValueError:
            summary = 'Vigencia inválida, revisar antes de usar: '+summary
        patterns = many(data.get('archivos', ''))
        targeted = name in many(data.get('features', ''))
        direct = any(covers(pattern, file) for pattern in patterns for file in changed)
        if name and not (direct or targeted or any(covers(pattern, file)
                                                 for pattern in patterns for file in paths)):
            others += 1
            continue
        if explain and data.get('fuente'):
            summary += ' · fuente: '+short(data['fuente'], 100)
        try:
            recent = date.fromisoformat(data.get('fecha', '')).toordinal()
        except ValueError:
            recent = 0
        rank = (not direct, not targeted, -recent, path)
        previous = [item.removesuffix('.md') for item in many(data.get('sustituye', ''))]
        found[path.stem] = (rank, path, summary, previous)
    # Un enlace circular o un antecedente desconocido no debe ocultar todas las notas.
    replaced = {old for _, _, _, prior in found.values() for old in prior}
    stack = list(found.keys() - replaced)
    hidden = set()
    while stack:
        for old in found[stack.pop()][3]:
            if old in found and old not in hidden:
                hidden.add(old)
                stack.append(old)
    active = []
    for key, (rank, path, summary, prior) in found.items():
        if key in hidden:
            continue
        links = [str(found[k][1]) for k in prior if k in found and k != key]
        if links:
            summary += ' · sustituye a '+listed(links)
        active.append((rank, path, summary))
    return [(path, summary) for _, path, summary in sorted(active)], others


def neighbours():
    """Relaciones entre archivos según graphify: quién usa a quién."""
    try:
        data = json.loads(GRAPH.read_text(encoding='utf8'))
        where = {node['id']: node.get('source_file') or '' for node in data['nodes']}
        uses, used = {}, {}
        for edge in data.get('links') or data.get('edges') or []:
            origin, target = where.get(edge['source'], ''), where.get(edge['target'], '')
            if origin != target and safe_path(origin) and safe_path(target):
                uses.setdefault(origin, {})[target] = None
                used.setdefault(target, {})[origin] = None
        return uses, used, str(data.get('built_at_commit') or '')
    except (OSError, ValueError, KeyError, TypeError, AttributeError):
        return {}, {}, ''


def listed(items, limit=6):
    items = list(items)
    rest = f' y {len(items)-limit} más' if len(items) > limit else ''
    return ', '.join(items[:limit])+rest


def safe_path(path):
    if not isinstance(path, str) or not path or any(ord(c) < 32 for c in path):
        return False
    p = Path(path.lower())
    private = {'.git', '.ssh', '.agent-team', '.harness-logs', 'id_rsa', 'id_ed25519',
               '.npmrc', '.netrc', 'credentials.json'}
    return (not p.is_absolute() and '..' not in p.parts and not private.intersection(p.parts)
            and not any(part.startswith('.env') for part in p.parts)
            and p.suffix.lower() not in ('.pem', '.key', '.p12', '.pfx'))


def available(path):
    p = Path(path)
    return (safe_path(path) and not p.is_symlink() and not any(d.is_symlink() for d in p.parents)
            and p.is_file())


def local_files(patterns, since, failed):
    """La misma expansión de Git sirve para el resumen y para todas las notas."""
    if not (patterns or since or failed):
        return [], [], set()
    base = 'HEAD'
    if since:
        if since.startswith('-'):
            raise ValueError
        ref = git('rev-parse', '--verify', since+'^{commit}').strip()
        base = git('merge-base', 'HEAD', ref).strip() if ref else ''
        if not base:
            sys.exit('No se pudo resolver la base de --since. Revisa la referencia y el historial.')
    files = git('ls-files', '-c', '-z').split('\0')
    new = git('ls-files', '-o', '--exclude-standard', '-z').split('\0')
    changed = set(git('diff', '--relative', '--no-renames', '--name-only', '-z', base, '--', '.').split('\0'))
    changed.update(new)
    selected = {}
    missing = []
    candidates = files + new
    for pattern in patterns:
        hits = [p for p in candidates if p and covers(pattern, p) and available(p)]
        selected.update(dict.fromkeys(hits))
        if not hits and safe_path(pattern):
            missing.append(pattern)
    if not patterns and since:
        selected.update(dict.fromkeys(p for p in candidates if p in changed and available(p)))
    if failed:
        if failed not in candidates or not available(failed):
            sys.exit('--failed necesita una ruta de prueba local visible para Git.')
        selected[failed] = None
    return list(selected), missing, changed.intersection(selected)


def locations(symbol, files, expanded):
    """Referencias de texto en el ámbito de la tarea. No copiar cuerpos ni logs."""
    pattern = re.compile(r'(?<!\w)' + re.escape(symbol) + r'(?!\w)')
    count = 0
    for path in files:
        if Path(path).stat().st_size > 1024*1024:
            continue
        for n, line in enumerate(read(path).splitlines(), 1):
            if pattern.search(line):
                yield f'- `{symbol}` · `{path}` L{n}'
                count += 1
                if count == 3 and not expanded:
                    return
                break


DECLARATION = re.compile(
    r'\s{0,8}(?:(?:export|default|declare|public|private|protected|internal|static|async|abstract|'
    r'final|open|override|suspend|sealed|data|partial|unsafe|pub(?:\([^)]*\))?)\s+)*'
    r'(?:function|class|interface|type|enum|struct|trait|impl|func|fn|fun|def|module|namespace|'
    r'protocol|record)\b[\s*(<]'
    r'|\s{0,4}(?:export\s+)?const\s+\w+\s*=\s*(?:async\s*)?(?:\([^)]*\)[^=]*|\w+\s*)=>'
    r'|\s{0,8}(?:public|protected|internal)\s+[^=;(]+\(')
LANGUAGES = {'.js', '.jsx', '.mjs', '.cjs', '.ts', '.tsx', '.mts', '.vue', '.svelte', '.go', '.rs',
             '.java', '.kt', '.cs', '.php', '.rb', '.swift', '.dart', '.scala'}


def signatures(path):
    """Declaraciones con su línea. El cuerpo se abre solo si hace falta."""
    if Path(path).stat().st_size > 1024*1024:
        return []
    text = read(path)
    if Path(path).suffix != '.py':
        if Path(path).suffix not in LANGUAGES:
            return []
        # shortcut: una expresión por línea, sin analizador. Cambiar a graphify si faltan declaraciones.
        return [(n, short(line.strip().rstrip('{ '), 120))
                for n, line in enumerate(text.splitlines(), 1) if DECLARATION.match(line)]
    found = []

    def visit(body, prefix=''):
        for node in body:
            if isinstance(node, ast.ClassDef):
                found.append((node.lineno, f'class {prefix}{node.name}'))
                visit(node.body, f'{prefix}{node.name}.')
            elif isinstance(node, (ast.FunctionDef, ast.AsyncFunctionDef)):
                returns = f' -> {ast.unparse(node.returns)}' if node.returns else ''
                found.append((node.lineno, short(f'def {prefix}{node.name}({ast.unparse(node.args)}){returns}', 120)))
    try:
        visit(ast.parse(text).body)
    except (SyntaxError, ValueError, RecursionError):
        return []
    return found


def signature_lines(files, expanded):
    lines = []
    for path in files if expanded else files[:15]:
        found = signatures(path)
        if found:
            shown = found if expanded else found[:20]
            rest = f' · y {len(found)-len(shown)} más' if len(found) > len(shown) else ''
            lines.append(f'- `{path}`: '+' · '.join(f'L{n} `{text}`' for n, text in shown)+rest)
    return lines


def review_notes():
    """Olvido controlado: señala las notas dudosas. Borrar o corregir lo decide quien las lee."""
    if not NOTES.is_dir():
        return []
    entries = {}
    for path in sorted(NOTES.glob('*.md')):
        if path.name != 'README.md' and not path.is_symlink():
            entries[path] = properties(read(path))
    dates = {}
    for path, data in entries.items():
        try:
            dates[path] = date.fromisoformat(data.get('fecha', ''))
        except ValueError:
            pass
    last, day = {}, ''
    if dates:
        log = git('-c', 'core.quotePath=false', 'log', '--relative', '--name-only',
                  f'--since={min(dates.values())}T00:00:00', '--format=%x00%cs')
        for line in log.splitlines():
            if line.startswith('\0'):
                day = line[1:]
            elif line:
                last.setdefault(line, day)
    tracked = [p for p in git('ls-files', '-co', '--exclude-standard', '-z').split('\0') if p]
    replaced = {old.removesuffix('.md') for data in entries.values()
                for old in many(data.get('sustituye', ''))}
    lines = []
    for path, data in entries.items():
        why = []
        until = data.get('vigente_hasta')
        try:
            if until and date.fromisoformat(until) < date.today():
                why.append(f'caducó el {until}')
        except ValueError:
            why.append('vigente_hasta no es una fecha')
        if path.stem in replaced:
            why.append('otra nota la sustituye')
        patterns = many(data.get('archivos', ''))
        gone = [p for p in patterns if not any(covers(p, file) for file in tracked)]
        if gone:
            why.append('ya no existe '+listed(gone))
        if not patterns and not data.get('features'):
            why.append('sin archivos ni features: ningún agente la recibe')
        if path not in dates:
            why.append('sin fecha válida')
        else:
            # El mismo día no cuenta: la nota suele entrar con el cambio que la motivó.
            changed = [file for file, when in last.items() if when > dates[path].isoformat()
                       and any(covers(p, file) for p in patterns)]
            if changed:
                why.append('cambió después de la nota: '+listed(sorted(changed), 3))
        if why:
            lines.append(f'- `{path}`: '+' · '.join(why))
    return lines


def code(files, missing, changed, options):
    uses, used, commit = neighbours() if files else ({}, {}, '')
    warning = ''
    if uses:
        known = re.fullmatch('[0-9a-f]{7,64}', commit)
        if known and not git('rev-parse', 'HEAD').strip().startswith(commit):
            warning = 'Grafo de otra revisión. Confirma las relaciones con una búsqueda.'
            uses, used = {}, {}
        elif not known or changed:
            warning = 'Relaciones sin confirmar. Verifica las rutas que hayan cambiado.'
    consumers = {p for item in changed for p in used.get(item, ())}

    def rank(path):
        if path == options.failed:
            return 0
        if path in changed:
            return 1
        if path in consumers:
            return 2
        return 3

    files.sort(key=rank)
    lines = []
    if warning:
        lines.append('- '+warning)
    labels = ('prueba fallida', 'modificado o nuevo', 'consumidor', 'ruta prevista')
    for path in (files if options.all else files[:15]):
        if Path(path).stat().st_size <= 1024*1024:
            detail = f'{len(read(path).splitlines())} líneas'
        else:
            detail = size(path)
        line = f'- `{path}` · {detail}'
        if used.get(path):
            line += f' · lo usan: {listed(used[path])}'
        if uses.get(path):
            line += f' · usa: {listed(uses[path])}'
        if options.explain:
            line += ' · '+labels[rank(path)]
        lines.append(line)
    if not options.all and len(files) > 15:
        lines.append(f'- y {len(files)-15} archivos más en esas rutas. Ver con `--all`.')
    if missing:
        lines.append('- Por crear: '+listed(missing, len(missing) if options.all else 12)
                     + (' · ver `--all`' if not options.all and len(missing) > 12 else ''))
    return lines


def pack(out, sections, options):
    """El objetivo limita solo el contexto opcional. Nunca corta un requisito."""
    def length(lines):
        return sum(len(line.encode('utf8')) + 1 for line in lines)

    if options.explain:
        out += ['', '## Selección', '',
                f'- Base: `{options.since or "HEAD"}`. Primero la prueba indicada, cambios y consumidores.',
                '- Notas por cambios, tarea y fecha. Estimación de tokens por bytes UTF-8/4.']
    if not options.budget:
        for heading, lines in sections:
            if lines:
                out.extend(['', heading, '', *lines])
        return '\n'.join(out)+'\n'
    notice = ['', 'Contexto opcional reducido por presupuesto. Amplía con `--all`.']
    remaining = 4*options.budget - length(out) - length(notice)
    if remaining < 0:
        out += ['', 'Preserva los requisitos aunque excedan el presupuesto. Divide la tarea o usa `--all`.']
    else:
        skipped = False
        for title, lines in sections:
            heading = ['', title, '']
            for line in lines:
                cost = length(heading)+length([line])
                if cost > remaining:
                    skipped = True
                    continue
                remaining -= cost
                out.extend(heading)
                out.append(line)
                heading = []
        if skipped:
            out += notice
    return '\n'.join(out)+'\n'


def rules():
    text = read('AGENTS.md')
    for title, first, last in sections(text):
        if 'reglas duras' in title.lower():
            body = '\n'.join(text.split('\n')[first:last])
            leads = re.findall(r'^- \*\*(.+?)\*\*', body, re.M | re.S)
            return [short(lead, 170) for lead in leads], f'L{first}-{last}'
    return [], ''


def specification(name, role, text, rows):
    spec = Path('specs')/name
    date = re.search(r'\[[xX]\]\s+Aprobado por humano\s+\(fecha:\s*(\d{4}-\d{2}-\d{2})\)', text)
    out = ['', f'## Requisitos ({spec}/requirements.md)', '',
           f'Aprobados por el humano el {date[1]}.' if date else
           '**Sin aprobación humana: no se implementa todavía.**', '', *requirements(text)]
    extra = outline(spec/'requirements.md', ('requisitos', 'aprobación'))
    if extra:
        out += ['', f'También en ese archivo: {extra}']
    decisions = [line for line in text.splitlines() if re.match(r'\s*[-*]\s+\[[ xX]\]\s+D[0-9]+\b', line)]
    if decisions:
        out += ['', 'Decisiones del producto', *decisions]
    left = [rid for _, rid, test, ref in rows if 'pendiente' in (test+ref).lower()]
    if role != 'spec_author' and left:
        out += ['', f'Pendientes según `{spec}/traceability.md`: {listed(left, 30)}']
    design = spec/'design.md'
    if design.is_file():
        out += ['', f'Diseño: `{design}` ({size(design)}). {outline(design)}']
    return out


def packet(name, role, options):
    everything = features()
    item, = [f for f in everything if f.get('name') == name]
    states = {f.get('name'): f.get('status') for f in everything}
    paths = [str(path) for path in item.get('files_affected') or []]
    text = read(f'specs/{name}/requirements.md')
    priority = f' · prioridad {item["priority"]}' if item.get('priority') else ''
    # Prefijo estable para el mismo rol, incluso al cambiar de tarea.
    out = []
    leads, where = rules() if options.reglas else ([], '')
    if leads:
        out += [f'## Reglas duras (detalle en AGENTS.md {where})', '',
                *[f'- {lead}' for lead in leads], '']
    out += [f'# Contexto de {name} · {role}', '',
            'Abre solo las líneas que necesites. Comprueba los supuestos antes de usarlos.', '',
            '## Feature', '', f'- Estado {item.get("status")}{priority}']
    if item.get('description'):
        out.append(f'- {short(item["description"], 400)}')
    for other in item.get('depends_on') or []:
        path = f'specs/{other}/requirements.md'
        out.append(f'- Depende de {other} ({states.get(other)})'
                   + (f': `{path}`' if Path(path).is_file() else ''))
    if role == 'spec_author' or not text:
        out += [f'- Criterio: {line}' for line in item.get('acceptance_criteria') or []]
    rows = list(trace(name))
    if text:
        out += specification(name, role, text, rows)

    files, missing, changed = local_files(paths, options.since, options.failed)
    code_lines = code(files, missing, changed, options)
    selected = []
    if options.failed or options.explain:
        links = []
        for number, rid, tests, _ in rows:
            for ref in tests.split(';'):
                file, _, case = ref.strip().strip('`').partition('::')
                if safe_path(file) and case and (not options.failed or file == options.failed):
                    links.append(f'- {rid} · `{file}::{short(case)}` · `specs/{name}/traceability.md` L{number}')
        selected.append(('## Casos declarados (requieren verificación)', links))
    if options.symbol:
        hits = list(locations(options.symbol, files, options.all))
        selected.append(('## Referencias locales', hits or ['Sin coincidencias en las rutas consultadas.']))
    if role != 'spec_author':
        reports = [Path(f'progress/{kind}_{name}.md') for kind in ('impl', 'review')]
        selected.append(('## Informes de esta feature',
                         [f'- `{p}` ({size(p)})' for p in reports if p.is_file()]))
    selected.append(('## Código previsto', code_lines))

    if options.outline:
        selected.append(('## Firmas (abre el cuerpo solo si lo vas a tocar)',
                         signature_lines(files, options.all)))

    if options.failed:
        changed.add(options.failed)
    related, others = notes(name, paths+files, changed, options.explain)
    lines = [f'- `{path}`: {summary}' for path, summary in related]
    if not options.all and len(lines) > 10:
        lines = lines[:10]+[f'- {len(lines)-10} notas relacionadas más. Ver con `--all`.']
    if others:
        lines.append(f'- Hay {others} más sin relación directa. Búscalas con: grep -ril <tema> {NOTES}')
    selected.append(('## Notas del equipo', lines))

    docs = []
    for path in DOCUMENTS[role]:
        if Path(path).is_file():
            state = properties(read(path)).get('status', '')
            docs.append(f'- `{path}`: {state}, sin contenido que leer' if state in UNDEFINED else
                        f'- `{path}` ({size(path)}): {outline(path)}')
    selected.append(('## Documentos: abre solo lo que haga falta', docs))
    return pack(out, selected, options)


def link(path, label):
    target = str(path)
    return f'[[{target[:-3] if target.endswith(".md") else target}|{label}]]'


def named(name):
    path = Path('specs')/str(name)/'requirements.md'
    return link(path, name) if path.is_file() else str(name)


def index():
    everything = features()
    groups = {state: [f for f in everything if f.get('status') == state] for state in STATES}
    out = ['---', 'tags: [harness, indice]', '---', '', '# Índice del proyecto', '',
           '> Lo escribe `bash scripts/harness context`. No lo edites: se regenera.', '',
           f'{len(groups["done"])} de {len(everything)} features terminadas.', '',
           '## Features abiertas', '']
    opened = []
    for state in STATES[:3]:
        for item in groups[state]:
            line = f'- {named(item.get("name"))} · {state}'
            if item.get('priority'):
                line += f' · {item["priority"]}'
            if item.get('depends_on'):
                line += ' · depende de '+', '.join(named(name) for name in item['depends_on'])
            if item.get('description'):
                line += ' · '+short(item['description'], 90)
            opened.append(line)
    out += opened or ['Ninguna.']
    if groups['done']:
        out += ['', '## Terminadas', '', ' · '.join(named(f.get('name')) for f in groups['done'])]
    found, _ = notes()
    if found:
        out += ['', '## Notas: decisiones y lecciones', '',
                *[f'- {link(path, path.stem)}: {summary}' for path, summary in found]]
    out += ['', '## Documentos', '']
    for path in sorted(Path('docs').glob('*.md')):
        if path != INDEX:
            state = properties(read(path)).get('status', '')
            out.append(f'- {link(path, path.stem)} · {size(path)}'+(f' · {state}' if state else ''))
    for path, label in (('docs/maps/README.md', 'diagramas'),
                        ('graphify-out/GRAPH_REPORT.md', 'grafo del código')):
        if Path(path).is_file():
            out.append(f'- {link(path, label)}')
    return '\n'.join(out)+'\n'


def write(path, text):
    if path.is_symlink() or path.parent.is_symlink():
        raise OSError
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary = path.with_name(path.name+'.tmp')
    temporary.write_text(text, encoding='utf8')
    os.replace(temporary, path)


def vault():
    """Ajustes de Obsidian, solo si la bóveda aún no tiene los suyos."""
    target = Path('.obsidian/app.json')
    ignored = ['/node_modules\\//', '.harness-logs/', 'graphify-out/', 'specs/_template/']
    if target.exists():
        print('Obsidian ya tiene ajustes en .obsidian/app.json y no se tocan. Para quitar ruido, excluye')
        print('node_modules/ y graphify-out/ en Archivos y enlaces, Archivos excluidos.')
        return
    write(target, json.dumps({'userIgnoreFilters': ignored}, indent=2)+'\n')
    print('OK .obsidian/app.json creado. El buscador y el grafo de Obsidian omiten dependencias y registros.')


def main(args):
    parser = argparse.ArgumentParser(prog='harness context', allow_abbrev=False)
    parser.add_argument('feature', nargs='?')
    parser.add_argument('role', nargs='?', choices=ROLES, default='implementer')
    parser.add_argument('--reglas', action='store_true')
    parser.add_argument('--obsidian', action='store_true')
    parser.add_argument('--since', metavar='REF', help='priorizar cambios desde la base común')
    parser.add_argument('--failed', metavar='RUTA', help='priorizar esta prueba fallida')
    parser.add_argument('--symbol', metavar='NOMBRE', help='localizar un símbolo en las rutas de la tarea')
    parser.add_argument('--outline', action='store_true', help='añadir las firmas de los archivos previstos')
    parser.add_argument('--review-notes', action='store_true', help='señalar notas caducadas o dudosas')
    parser.add_argument('--explain', action='store_true', help='explicar la selección')
    limit = parser.add_mutually_exclusive_group()
    limit.add_argument('--all', action='store_true', help='mostrar también las rutas y notas omitidas')
    limit.add_argument('--budget', type=int, metavar='N', help='objetivo de tokens estimados, 0 sin límite')
    options = parser.parse_args(args)
    if options.review_notes:
        if len(args) > 1:
            parser.error('--review-notes va solo')
        print('\n'.join(review_notes()) or 'Notas al día: nada que revisar.')
        return
    if not options.feature and len(args) > int(options.obsidian) + int(options.reglas):
        parser.error('indica una feature para seleccionar el contexto')
    if options.obsidian and options.feature:
        parser.error('--obsidian genera el índice del proyecto')
    if options.budget is not None and options.budget < 0:
        parser.error('--budget necesita un entero no negativo')
    if options.symbol is not None and not re.fullmatch(r'[\w.$:-]{1,128}', options.symbol):
        parser.error('--symbol necesita un identificador literal')
    if options.obsidian:
        vault()
        write(INDEX, index())
        print(f'OK {INDEX} al día. Ábrelo desde Obsidian junto a docs/tablero.base.')
    elif not options.feature:
        text = index()
        # Una copia del equipo solo guarda los archivos que registra el coordinador.
        if not Path('.agent-team/encargo.md').is_file():
            write(INDEX, text)
        print(text, end='')
    elif re.fullmatch(r'[A-Za-z0-9][\w.-]*', options.feature):
        print(packet(options.feature, options.role, options), end='')
    else:
        raise ValueError


if __name__ == '__main__':
    try:
        main(sys.argv[1:])
    except (OSError, ValueError, TypeError, AttributeError, KeyError):
        sys.exit('Uso: harness context [<feature> [implementer|reviewer|spec_author]] | --obsidian. '
                 'Comprueba el nombre y feature_list.json.')
