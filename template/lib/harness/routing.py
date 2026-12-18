"""Selección local y determinista. La tarea nunca suministra nombres de modelo."""
import fnmatch
import json
import os
from pathlib import Path
import re
import sys


def select(feature, role, client, reason, profile, critical):
    policy = json.loads(Path('docs/team-models.json').read_text(encoding='utf8'))
    features = json.loads(Path('feature_list.json').read_text(encoding='utf8'))
    item, = [f for f in features if f['name'] == feature]
    if role not in ('implementer', 'reviewer', 'spec_author', 'query'):
        raise ValueError
    if client not in ('claude', 'codex', 'opencode', 'omniroute', 'openrouter'):
        raise ValueError
    allowed = policy[client]
    for tier in ('light', 'standard', 'complex'):
        if not re.fullmatch(r'[A-Za-z0-9][A-Za-z0-9_./:+-]{0,159}', allowed[tier]):
            raise ValueError
    levels = ('', 'lite', 'standard', 'full')
    profile = max(profile, os.environ.get('HARNESS_PROFILE', ''), key=levels.index)
    files = item.get('files_affected', [])
    dependencies = item.get('depends_on', [])
    if any(not isinstance(group, list) or not all(isinstance(v, str) and v for v in group)
           for group in (files, dependencies)):
        raise ValueError
    if profile == 'full':
        tier, cause = 'complex', 'full'
    elif role == 'reviewer':
        tier, cause = 'complex', 'revision'
    elif reason != 'nueva':
        tier, cause = 'complex', 'reintento'
    elif critical and (not files or any(
            fnmatch.fnmatchcase((path[2:] if path.startswith('./') else path), pattern)
            for path in files for pattern in critical.split())):
        tier, cause = 'complex', 'ruta-critica'
    elif item.get('priority') in ('P0', 'P1') or len(files) >= 5 or len(dependencies) >= 2:
        tier, cause = 'complex', 'prioridad-o-alcance'
    elif len(files) == 1 and not dependencies and profile in ('', 'lite'):
        tier, cause = 'light', 'acotada'
    else:
        tier, cause = 'standard', 'normal'
    return allowed[tier], tier, cause


if __name__ == '__main__':
    try:
        print(*select(*sys.argv[1:]), sep='\t')
    except (OSError, ValueError, TypeError, KeyError, AttributeError, RecursionError):
        sys.exit('Revisa la tarea, el cliente y los tres modelos permitidos en docs/team-models.json')
