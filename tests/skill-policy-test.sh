#!/usr/bin/env bash
# Datos locales sintéticos. No se consulta a ningún cliente ni a una pasarela.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/harness-skills-policy.XXXXXXXX")"
trap 'rm -rf "$tmp"' EXIT
export HOME="$tmp/home"
unset HARNESS_ROOT HARNESS_PROFILE TEAM_ADAPTIVE_ROUTING
mkdir -p "$HOME" "$tmp/app"
cd "$tmp/app"
python3 -I - "$root/template" <<'PY'
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys

template = Path(sys.argv[1])
for folder in ('scripts', 'lib/harness'):
    shutil.copytree(template/folder, folder)


def write(path, content):
    path = Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(content if isinstance(content, str) else json.dumps(content), encoding='utf8')


def run(*args, ok=True):
    result = subprocess.run(args, capture_output=True, text=True, timeout=20)
    assert (result.returncode == 0) == ok, (args, result.returncode, result.stdout, result.stderr)
    assert 'Traceback' not in result.stderr, result.stderr
    return result.stdout if ok else result.stderr


def skills(*args, **kw):
    return run('bash', 'scripts/harness', 'skills', *args, **kw)


def route(*args, **kw):
    return run(sys.executable, '-I', 'lib/harness/routing.py', *args, **kw)


write('feature_list.json', [{'name': 'tienda', 'files_affected': ['web/listado.vue', 'web/precio.ts']},
                            {'name': 'cobros', 'files_affected': ['api/cobro.py']}])
write('.claude/skills/skills.lock', 'ponytail\tlocal\t-\t-\t-\nfixing-accessibility\tlocal\t-\t-\t-\n')
for skill in ('ponytail', 'improve-ui', 'fixing-accessibility'):
    write(f'.claude/skills/{skill}/SKILL.md', f'---\ndescription: {skill}\n---\n')
write('.kilo/skills/extra/SKILL.md', 'solo kilo')
audit = skills('audit')
assert 'Contexto fijo por sesión (kilo)' in audit and 'Contexto fijo por sesión (opencode)' in audit
explain = ('explain', 'tienda', 'implementer', 'opencode')
out = skills(*explain)
assert 'ponytail · sí · sí · desconocido · desconocido' in out
assert 'improve-ui · sí · no' in out  # fuera del lock
assert 'extra ·' not in out
out = skills('explain', 'tienda', 'reviewer', 'kilo')
assert 'fixing-accessibility · sí · sí' in out and 'extra · sí · no' in out
receipt = dict(feature='tienda', role='implementer', client='opencode', requested=['ponytail'], loaded=[])
write('uso.json', receipt)
assert 'ponytail · sí · sí · sí · no' in skills(*explain, 'uso.json')
write('uso.json', dict(receipt, feature='otra'))
skills(*explain, 'uso.json', ok=False)
write(Path.home()/'.claude/skills/ponytail/SKILL.md', 'versión local distinta')
assert 'ponytail · conflicto · no' in skills(*explain)
print('PASS: inventario por cliente, sugerencias, colisiones y recibos de skills')

trial = dict(client='codex', model='mini', profile='eco', skill='ponytail', task='tienda', base='abc',
             trial='1', variant='A', tokens=100, seconds=4, retries=0, accepted=True)
other = dict(trial, variant='B', accepted=False, seconds=6)
rows = [trial, other, dict(trial, trial='2', tokens=40, accepted=False, retries=1, seconds=2),
        dict(other, trial='2')]


def compare(data, ok=True):
    write('pares.jsonl', ''.join(json.dumps(item)+'\n' for item in data))
    return skills('compare', 'pares.jsonl', ok=ok)


out = compare(rows)
assert 'A 1/2 aceptadas 140.0 tokens/aceptada, 3.0 s mediana, 1 reintentos' in out
assert 'B 0/2 aceptadas desconocido' in out
for bad in (rows[:-1], rows+[trial], [trial, dict(other, base='otro')], [trial, dict(other, tokens=-1)]):
    compare(bad, ok=False)
print('PASS: pares A/B comparables, costes por aceptación y rechazos')

models = {k: dict(light='mini', standard='medio', complex='grande') for k in ('codex', 'claude')}
write('docs/team-models.json', models)
policy_file = Path('docs/team-policy.json')
allow = dict(classes=['private', 'public'], round_micro_usd=25)
policy = dict(default='private', features={'tienda': 'public'}, max_round_micro_usd=25,
              routes={'codex': {'mini': allow, 'medio': allow, 'grande': dict(allow, round_micro_usd=26),
                                'omniroute/auto': allow},
                      'claude': {'mini': dict(allow, classes=['public'])},
                      'kilo': {'omniroute/auto': allow},
                      'openrouter': {'modelo': allow}, 'opencode': {'opencode-go/mini': allow}})
args = ('cobros', 'implementer', 'codex', 'nueva', 'eco', '')
assert route(*args).startswith('mini\tlight')  # compatibilidad sin política
write(policy_file, policy)
assert route(*args).startswith('mini\tlight')
route('--authorize', 'tienda', 'kilo', 'omniroute/auto')
route('--authorize', 'cobros', 'opencode2', 'opencode-go/mini')
for client, model in [('kilo', 'omniroute/auto'), ('openrouter', 'modelo'), ('codex', 'omniroute/auto'),
                      ('claude', 'mini'), ('codex', 'sin-declarar'), ('codex', '-'), ('codex', 'grande')]:
    route('--authorize', 'cobros', client, model, ok=False)
route('cobros', 'query', 'codex', 'nueva', 'full', '', ok=False)
write(policy_file, dict(policy, max_round_micro_usd=True))
route(*args, ok=False)
write(policy_file, '{"default":"public",'+json.dumps(policy)[1:])
route(*args, ok=False)
policy_file.rename('policy-real.json')
policy_file.symlink_to('../policy-real.json')
route(*args, ok=False)
policy_file.unlink()
write(policy_file, policy)
print('PASS: política de privacidad y coste, referencias fijas y consultas')

# Simular solo la disponibilidad, conservando selección y lectura del historial reales.
sys.dont_write_bytecode = True
sys.path.insert(0, str(Path('lib/harness').resolve()))
import routing
routing.ready = lambda _: True
assert routing.choose('cobros', 'implementer', 'nueva', 'eco', '', '1', '', '', 'claude codex')[0] == 'codex'
usage = Path('.agent-team/usage')
ledger = []
for i, status in enumerate(['failed', 'failed', 'ok']):
    folder = usage/f'round.{i}'
    ledger.append(f'{folder.name}\t0\tcobros\timplementer\tcodex\t0\t0\n')
    write(folder/'outcome.tsv', status+'\t2\n')
    write(folder/'usage.tsv', '50\t10\t5\n')
    write(folder/'route.tsv', 'mini\tlight\tacotada\n')
write(usage/'rounds.tsv', ''.join(ledger))
samples = routing.history('implementer', 'codex', ('mini', 'light'))
assert len(samples) == 3
assert routing.rank(samples)[1] == -15  # se incluyen los dos intentos fallidos en el coste por éxito
assert routing.rank(samples) > routing.rank([(ok, s, t, None) for ok, s, t, _ in samples])
assert routing.rank(samples) > routing.rank([(ok, s, t, 6) for ok, s, t, _ in samples])
os.environ['TEAM_ADAPTIVE_ROUTING'] = '1'
assert route(*args).startswith('medio\tstandard\tfallos-recientes')
print('PASS: historial con coste, preferencia y escalado adaptativo')
PY
