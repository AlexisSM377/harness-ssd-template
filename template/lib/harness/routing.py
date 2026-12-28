"""Selección local y determinista. La tarea nunca suministra nombres de modelo."""
import fnmatch
import json
import os
from pathlib import Path
import re
import sys
from statistics import median

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from gateway import INCLUDED, base, covered, problem
from subscriptions import ready


TIERS = ('light', 'standard', 'complex')



class Denied(ValueError):
    """Una ruta excluida puede descartarse antes de reservar cuota."""


def unique_keys(pairs):
    data = dict(pairs)
    if len(data) != len(pairs):
        raise ValueError
    return data


def authorize(feature, client, model):
    """Política optativa del coordinador, válida también para consultas y modelos fijos."""
    path = Path('docs/team-policy.json')
    if path.is_symlink():
        raise ValueError
    if not path.exists():
        return
    policy = json.loads(path.read_bytes(), object_pairs_hook=unique_keys)
    if set(policy) != {'default', 'features', 'routes', 'max_round_micro_usd'}:
        raise ValueError
    security = policy['features'].get(feature, policy['default'])
    ceiling = policy['max_round_micro_usd']
    if security not in ('public', 'private') or type(ceiling) is not int or ceiling < 0:
        raise ValueError
    vendor = base(client)
    if security == 'private' and (vendor in ('kilo','omniroute','openrouter') or
                                  model.startswith(('omniroute/','openrouter/'))):
        raise Denied('proveedor final sin verificar para datos privados')
    rule = policy['routes'].get(vendor, {}).get(model)
    if not rule or not model or model == '-':
        raise Denied('modelo sin autorización explícita en docs/team-policy.json')
    if (set(rule) != {'classes','round_micro_usd'} or not isinstance(rule['classes'],list)
            or type(rule['round_micro_usd']) is not int or rule['round_micro_usd'] < 0):
        raise ValueError
    if security not in rule['classes'] or rule['round_micro_usd'] > ceiling:
        raise Denied('clase de datos o coste por ronda no permitido')


def allowed_models(client, routing=True):
    """Los del proyecto. Kilo solo va por OmniRoute: si no eliges, reparte OmniRoute."""
    policy = json.loads(Path('docs/team-models.json').read_text(encoding='utf8')) if routing else {}
    default = dict.fromkeys(TIERS, 'omniroute/auto') if client == 'kilo' else None
    return policy.get(client, default)


def select(feature, role, client, reason, profile, critical, routing=True):
    features = json.loads(Path('feature_list.json').read_text(encoding='utf8'))
    item, = [f for f in features if f['name'] == feature]
    if role not in ('implementer', 'reviewer', 'spec_author', 'query'):
        raise ValueError
    if base(client) not in ('claude', 'codex', 'opencode', 'kilo', 'agy', 'omniroute', 'openrouter'):
        raise ValueError
    allowed = allowed_models(client, routing)
    if routing and allowed is None:
        raise KeyError(client)
    if allowed:
        for tier in TIERS:
            if not re.fullmatch(r'[A-Za-z0-9][A-Za-z0-9_./:+-]{0,159}', allowed[tier]):
                raise ValueError
    levels = ('', 'eco', 'lite', 'standard', 'full')
    profile = max(profile, os.environ.get('HARNESS_PROFILE', ''), key=levels.index)
    files = item.get('files_affected', [])
    dependencies = item.get('depends_on', [])
    if any(not isinstance(group, list) or not all(isinstance(v, str) and v for v in group)
           for group in (files, dependencies)):
        raise ValueError
    if profile == 'full':
        tier, cause = 'complex', 'full'
    elif role == 'reviewer' and profile != 'eco':
        tier, cause = 'complex', 'revision'
    elif reason != 'nueva':
        tier, cause = 'complex', 'reintento'
    elif critical and (not files or any(
            fnmatch.fnmatchcase((path[2:] if path.startswith('./') else path), pattern)
            for path in files for pattern in critical.split())):
        tier, cause = 'complex', 'ruta-critica'
    elif item.get('priority') in ('P0', 'P1') or len(files) >= 5 or len(dependencies) >= 2:
        tier, cause = 'complex', 'prioridad-o-alcance'
    elif role == 'reviewer':
        tier, cause = 'standard', 'revision-eco'
    elif len(files) == 1 and not dependencies and profile in ('', 'eco', 'lite'):
        tier, cause = 'light', 'acotada'
    else:
        tier, cause = 'standard', 'normal'
    # Solo escalar con permiso explícito. Nunca bajar Full, revisión o reintento.
    if routing and tier != 'complex' and os.environ.get('TEAM_ADAPTIVE_ROUTING') == '1':
        recent = history(role, client, (allowed[tier], tier))[:3]
        if len(recent) == 3 and sum(not sample[0] for sample in recent) >= 2:
            tier = 'standard' if tier == 'light' else 'complex'
            cause = 'fallos-recientes'
    chosen = allowed[tier] if allowed else '-'
    authorize(feature, client, chosen)
    return chosen, tier, cause


def history(role, client, route):
    """Solo rondas cerradas del mismo rol, cliente, modelo solicitado y nivel."""
    root = Path('.agent-team/usage')
    ledger = root/'rounds.tsv'
    samples = []
    if not ledger.exists():
        return samples
    for line in reversed(ledger.read_text().splitlines()):
        rid, _, _, previous_role, previous_client, _, _ = line.split('\t')
        if (role, client) != (previous_role, previous_client):
            continue
        if not re.fullmatch(r'round\.[a-zA-Z0-9]+', rid):
            raise ValueError
        folder = root/rid
        if folder.is_symlink():
            raise ValueError
        try:
            status, duration = (folder/'outcome.tsv').read_text().split()
            if tuple((folder/'route.tsv').read_text().split()[:2]) != route[:2]:
                continue
        except FileNotFoundError:
            continue
        if status not in ('ok', 'failed') or not duration.isdecimal():
            raise ValueError
        tokens = cost = None
        if (folder/'usage.tsv').is_file():
            inp, out, raw_cost = (folder/'usage.tsv').read_text().split()
            cost = int(raw_cost)
            if cost < 0:
                raise ValueError
            tokens = int(inp) + int(out)
        elif (folder/'observed.json').is_file():
            obs = json.loads((folder/'observed.json').read_bytes())
            tokens = int(obs['input_tokens']) + int(obs['output_tokens'])
        samples.append((status == 'ok', int(duration), tokens, cost))
        if len(samples) == 30:
            break
    return samples


def rank(samples):
    # Con pocas observaciones se conserva la prioridad por carga y orden del equipo.
    if len(samples) < 3:
        return (0.5, float('-inf'), float('-inf'), float('-inf'))
    wins = [item for item in samples if item[0]]
    costs = [item[2] for item in wins if item[2] is not None]
    # Coste por éxito: se incluyen también los intentos fallidos.
    money = [item[3] for item in samples if item[3] is not None]
    return ((len(wins)+1)/(len(samples)+2),
            -sum(money)/len(wins) if len(money) == len(samples) and wins else float('-inf'),
            -median(costs) if len(costs) == len(wins) and wins else float('-inf'),
            -median(item[1] for item in wins) if wins else float('-inf'))


def models_of(client):
    return set((allowed_models(client) or {}).values())


def choose(feature, role, reason, profile, critical, routing, pinned, excluded, pool):
    options = []
    notes = []
    # Con OmniRoute desactivado, Kilo ni siquiera forma parte del equipo.
    if base(pinned) == 'kilo' and pinned not in pool.split():
        notes += filter(None, [problem('omniroute/auto')])
    for client in pool.split():
        if (pinned and client != pinned) or client in excluded.split() or not ready(client):
            continue
        try:
            route = select(feature, role, client, reason, profile, critical, routing == '1')
        except Denied as exc:
            notes.append(f'{client}: {exc}')
            continue
        except KeyError:
            if pinned:
                raise
            notes.append(f'{client} no tiene modelos en docs/team-models.json: no participa.')
            continue
        # Sin un modelo incluido, OpenCode y Kilo podrían generar cargos.
        reason_out = ('' if covered(client, route[0]) else
                      f'{client} necesita TEAM_MODEL_ROUTING=1 y modelos '
                      f'{" u ".join(p+"…" for p in INCLUDED[base(client)])} en docs/team-models.json.') or problem(route[0])
        # Otra instancia del mismo cliente solo es independiente con otro modelo.
        twins = [other for other in excluded.split() if other != client and base(other) == base(client)]
        if not reason_out and role == 'reviewer' and any(route[0] in models_of(twin) for twin in twins):
            reason_out = f'{client} usa el mismo modelo que quien la implementó: dale otro en docs/team-models.json.'
        if not reason_out and client == 'agy' and route[0] != '-' and not route[0].startswith('gemini-'):
            reason_out = 'agy se usa con modelos gemini-…: es la cuota que el harness sabe leer.'
        if reason_out:
            notes.append(reason_out)
            continue
        samples = history(role, client, route)
        options.append((rank(samples), client, route, len(samples)))
    if not options:
        sys.exit('Pausa sin envío. Revisa team quota, la sesión, la política de modelos y la independencia del rol.'
                 + ''.join(' '+note for note in dict.fromkeys(notes)))
    _, client, route, size = max(options, key=lambda option: option[0])
    return client, *route, str(size)


if __name__ == '__main__':
    try:
        if sys.argv[1] == '--authorize':
            authorize(*sys.argv[2:])
            sys.exit(0)
        result = choose(*sys.argv[2:]) if sys.argv[1] == '--choose' else select(*sys.argv[1:])
        print(*result, sep='\t')
    except Denied as exc:
        sys.exit(f'Pausa sin envío. {exc}')
    except (OSError, ValueError, TypeError, KeyError, AttributeError, RecursionError, OverflowError):
        sys.exit('Revisa la tarea, el historial y los modelos permitidos en docs/team-models.json')
