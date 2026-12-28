"""Recomendaciones locales y comparación pareada. Nunca carga ni modifica una skill."""
from collections import defaultdict
import json
from pathlib import Path
import re
from statistics import median
import sys


def names(data):
    if not isinstance(data, list) or not all(isinstance(x, str) for x in data):
        raise ValueError
    return set(data)


def recommendations(item, role):
    paths = item.get('files_affected', [])
    signals = ' '.join([item['name'], item.get('description', ''), *paths]).lower()
    if role == 'spec_author':
        return ['harness-product-design']
    result = []
    if re.search(r'bug|fall[oa]|regresi|error|depur', signals):
        result.append('systematic-debugging')
    if re.search(r'\.([jt]sx|vue|css|svelte|html)\b|frontend|interfaz|pantalla', signals):
        result.append('fixing-accessibility' if role == 'reviewer' else 'improve-ui')
    if role == 'implementer':
        result.append('harness-cambio-minimo' if len(paths)==1 else 'ponytail')
    return result[:2]


def explain(feature, role, client, receipt=None):
    if role not in ('spec_author', 'implementer', 'reviewer'):
        raise ValueError
    if client not in ('codex', 'claude', 'gemini', 'agy', 'opencode', 'kilo'):
        raise ValueError
    item, = [f for f in json.loads(Path('feature_list.json').read_bytes()) if f['name']==feature]
    suggestions = recommendations(item, role)
    found = defaultdict(set)
    project = set()
    for line in sys.stdin:
        name, scope, clients, _, _, _, digest, _ = line.rstrip('\n').split('\t')
        audience = set(clients.split(','))
        if 'codex' in audience or 'claude' in audience:
            audience.update({'opencode','kilo'})
        if client in audience:
            found[name].add(digest)
            if scope == 'proyecto':
                project.add(name)
    locked = {line.split('\t')[0] for line in Path('.claude/skills/skills.lock').read_text().splitlines()}
    report = {}
    if receipt:
        report = json.loads(Path(receipt).read_bytes())
        if [report[x] for x in ('feature','role','client')] != [feature,role,client]:
            raise ValueError
    print('skill · disponible · sugerida · solicitada · cargada')
    for name in sorted(found):
        status = 'conflicto' if len(found[name]) != 1 else 'sí'
        suggest = name in suggestions and name in locked and name in project and status == 'sí'
        states = [('sí' if name in names(report[key]) else 'no') if key in report else 'desconocido'
                  for key in ('requested','loaded')]
        print(name, status, 'sí' if suggest else 'no', *states, sep=' · ')


def compare(filename):
    # Una fila por tarea y variante, contando todas sus rondas y rechazos.
    pairs = defaultdict(dict)
    for line in Path(filename).read_text(encoding='utf8').splitlines():
        x = json.loads(line)
        key = tuple(x[k] for k in ('client','model','profile','skill','task','base','trial'))
        if not all(isinstance(v,str) and v for v in key):
            raise ValueError
        variant = x['variant']
        if variant not in ('A','B') or variant in pairs[key] or type(x['accepted']) is not bool:
            raise ValueError
        for k in ('tokens','seconds','retries'):
            if type(x[k]) is not int or x[k]<0:
                raise ValueError
        pairs[key][variant] = x
    if not pairs or any(len(pair)!=2 for pair in pairs.values()):
        raise ValueError
    groups = defaultdict(list)
    for key, pair in pairs.items():
        groups[key[:4]].append(pair)
    for group, trials in sorted(groups.items()):
        print(*group, f'{len(trials)} pares')
        for variant in 'AB':
            rows = [t[variant] for t in trials]
            ok = sum(r['accepted'] for r in rows)
            per = round(sum(r['tokens'] for r in rows)/ok, 1) if ok else 'desconocido'
            print(variant, f'{ok}/{len(rows)} aceptadas', per, 'tokens/aceptada,',
                  median(r['seconds'] for r in rows), 's mediana,',
                  sum(r['retries'] for r in rows), 'reintentos')


if __name__ == '__main__':
    try:
        {'explain': explain, 'compare': compare}[sys.argv[1]](*sys.argv[2:])
    except (OSError, ValueError, TypeError, KeyError, AttributeError, IndexError, RecursionError):
        sys.exit('Comprueba la tarea, rol, cliente y los recibos o pares A/B de skills.')
