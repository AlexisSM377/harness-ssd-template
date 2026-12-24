"""Paquete de contexto por feature e índice del proyecto para agentes y Obsidian.

Solo lee archivos del proyecto. En lugar de copiar documentos, dice qué hay en
cada uno y en qué líneas, para que un agente abra la parte que necesita.
"""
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


def pending(feature):
    text = read(f'specs/{feature}/traceability.md')
    rows = re.findall(r'^\|\s*(R[^|]*?)\s*\|(.*)$', text, re.M)
    return [name for name, rest in rows if 'pendiente' in rest.lower()]


def covers(pattern, path):
    pattern, path = pattern.rstrip('/'), path.rstrip('/')
    return (fnmatch.fnmatch(path, pattern) or path.startswith(pattern+'/')
            or pattern.startswith(path+'/'))


def notes():
    found = []
    for path in sorted(NOTES.glob('*.md')) if NOTES.is_dir() else ():
        if path.name == 'README.md':
            continue
        data = properties(read(path))
        summary = short(data.get('resumen') or path.stem.replace('-', ' '), 180)
        found.append((path, summary, many(data.get('archivos', '')), many(data.get('features', ''))))
    return found


def neighbours():
    """Relaciones entre archivos según graphify: quién usa a quién."""
    try:
        data = json.loads(GRAPH.read_text(encoding='utf8'))
        where = {node['id']: node.get('source_file') or '' for node in data['nodes']}
        uses, used = {}, {}
        for edge in data.get('links') or data.get('edges') or []:
            origin, target = where.get(edge['source'], ''), where.get(edge['target'], '')
            if origin and target and origin != target:
                uses.setdefault(origin, {})[target] = None
                used.setdefault(target, {})[origin] = None
        return uses, used, str(data.get('built_at_commit') or '')
    except (OSError, ValueError, KeyError, TypeError, AttributeError):
        return {}, {}, ''


def listed(items, limit=6):
    items = list(items)
    rest = f' y {len(items)-limit} más' if len(items) > limit else ''
    return ', '.join(items[:limit])+rest


def code(patterns):
    if not patterns:
        return []
    tracked = git('ls-files', '-co', '--exclude-standard').split('\n')
    files, missing = [], []
    for pattern in patterns:
        hits = [path for path in tracked if path and covers(pattern, path) and Path(path).is_file()]
        files += [path for path in hits if path not in files]
        if not hits:
            missing.append(pattern)
    uses, used, commit = neighbours()
    lines = []
    for path in files[:15]:
        text = f'- `{path}` · {len(read(path).splitlines())} líneas'
        if used.get(path):
            text += f' · lo usan: {listed(used[path])}'
        if uses.get(path):
            text += f' · usa: {listed(uses[path])}'
        lines.append(text)
    if len(files) > 15:
        lines.append(f'- y {len(files)-15} archivos más en esas rutas')
    if missing:
        lines.append(f'- Por crear: {listed(missing, 12)}')
    if files and re.fullmatch('[0-9a-f]{7,64}', commit):
        behind = git('rev-list', '--count', f'{commit}..HEAD').strip()
        if behind not in ('', '0'):
            lines.append(f'- Relaciones de hace {behind} commits: confírmalas con una búsqueda.')
    return lines


def rules():
    text = read('AGENTS.md')
    for title, first, last in sections(text):
        if 'reglas duras' in title.lower():
            body = '\n'.join(text.split('\n')[first:last])
            leads = re.findall(r'^- \*\*(.+?)\*\*', body, re.M | re.S)
            return [short(lead, 170) for lead in leads], f'L{first}-{last}'
    return [], ''


def specification(name, role, text):
    spec = Path('specs')/name
    date = re.search(r'\[[xX]\]\s+Aprobado por humano\s+\(fecha:\s*(\d{4}-\d{2}-\d{2})\)', text)
    out = ['', f'## Requisitos ({spec}/requirements.md)', '',
           f'Aprobados por el humano el {date[1]}.' if date else
           '**Sin aprobación humana: no se implementa todavía.**', '', *requirements(text)]
    extra = outline(spec/'requirements.md', ('requisitos', 'aprobación'))
    if extra:
        out += ['', f'También en ese archivo: {extra}']
    left = pending(name)
    if role == 'implementer' and left:
        out += ['', f'Pendientes según `{spec}/traceability.md`: {listed(left, 30)}']
    design = spec/'design.md'
    if design.is_file():
        out += ['', f'Diseño: `{design}` ({size(design)}). {outline(design)}']
    return out


def packet(name, role, with_rules):
    if role not in ROLES:
        raise ValueError
    everything = features()
    item, = [f for f in everything if f.get('name') == name]
    states = {f.get('name'): f.get('status') for f in everything}
    paths = [str(path) for path in item.get('files_affected') or []]
    text = read(f'specs/{name}/requirements.md')
    priority = f' · prioridad {item["priority"]}' if item.get('priority') else ''
    out = [f'# Contexto de {name} · {role}', '',
           'Sale de los archivos del proyecto. Lo que aparece aquí no hace falta volver a',
           'leerlo. De los documentos, abre solo las líneas que necesites.', '',
           '## Feature', '', f'- Estado {item.get("status")}{priority}']
    if item.get('description'):
        out.append(f'- {short(item["description"], 400)}')
    for other in item.get('depends_on') or []:
        path = f'specs/{other}/requirements.md'
        out.append(f'- Depende de {other} ({states.get(other)})'
                   + (f': `{path}`' if Path(path).is_file() else ''))
    if role == 'spec_author' or not text:
        out += [f'- Criterio: {short(line, 300)}' for line in item.get('acceptance_criteria') or []]
    if text:
        out += specification(name, role, text)

    lines = code(paths)
    if lines:
        out += ['', '## Código previsto', '', *lines]

    if role != 'spec_author':
        reports = [Path(f'progress/{kind}_{name}.md') for kind in ('impl', 'review')]
        existing = [f'- `{path}` ({size(path)})' for path in reports if path.is_file()]
        if existing:
            out += ['', '## Informes de esta feature', '', *existing]

    related, others = [], 0
    for path, summary, patterns, names in notes():
        if name in names or any(covers(pattern, file) for pattern in patterns for file in paths):
            related.append(f'- `{path}`: {summary}')
        else:
            others += 1
    if related or others:
        out += ['', '## Notas del equipo', '', *related[:10]]
        if others:
            out.append(f'- Hay {others} más sin relación directa. Búscalas con: grep -ril <tema> {NOTES}')

    out += ['', '## Documentos: abre solo lo que haga falta', '']
    for path in DOCUMENTS[role]:
        if Path(path).is_file():
            state = properties(read(path)).get('status', '')
            out.append(f'- `{path}`: {state}, sin contenido que leer' if state in UNDEFINED else
                       f'- `{path}` ({size(path)}): {outline(path)}')

    leads, where = rules() if with_rules else ([], '')
    if leads:
        out += ['', f'## Reglas duras (detalle en AGENTS.md {where})', '',
                *[f'- {lead}' for lead in leads]]
    return '\n'.join(out)+'\n'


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
    found = notes()
    if found:
        out += ['', '## Notas: decisiones y lecciones', '',
                *[f'- {link(path, path.stem)}: {summary}' for path, summary, _, _ in found]]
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
    with_rules = '--reglas' in args
    args = [arg for arg in args if arg != '--reglas']
    if args == ['--obsidian']:
        vault()
        write(INDEX, index())
        print(f'OK {INDEX} al día. Ábrelo desde Obsidian junto a docs/tablero.base.')
    elif not args:
        text = index()
        # Una copia del equipo solo guarda los archivos que registra el coordinador.
        if not Path('.agent-team/encargo.md').is_file():
            write(INDEX, text)
        print(text, end='')
    elif len(args) <= 2 and re.fullmatch(r'[A-Za-z0-9][\w.-]*', args[0]):
        print(packet(args[0], args[1] if len(args) > 1 else 'implementer', with_rules), end='')
    else:
        raise ValueError


if __name__ == '__main__':
    try:
        main(sys.argv[1:])
    except (OSError, ValueError, TypeError, AttributeError, KeyError):
        sys.exit('Uso: harness context [<feature> [implementer|reviewer|spec_author]] | --obsidian. '
                 'Comprueba el nombre y feature_list.json.')
