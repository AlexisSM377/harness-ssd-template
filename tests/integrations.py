"""Pruebas sin credenciales, red externa ni clientes del usuario."""
import http.server
import json
import os
from pathlib import Path
import runpy
import subprocess
import threading
from unittest.mock import patch

# Los dobles HTTP prueban exclusivamente la modalidad externa explícita.
os.environ['HARNESS_SPEND_POLICY'] = 'external'
tmp = Path.cwd().parent
os.environ.pop("HARNESS_PROFILE", None)
ledger = Path('.agent-team/usage')
inbox = tmp/'receipts'
inbox.mkdir(mode=0o700)
config = Path('init.config.sh')
with config.open('a') as f:
    print(f'''
TEAM_TRACK_USAGE=1
TEAM_RECEIPT_DIR="{inbox}"
TEAM_TOKEN_BUDGET=110
ROUND_TOKEN_RESERVE=50
TEAM_COST_BUDGET_MICRO_USD=45
ROUND_COST_RESERVE_MICRO_USD=20
HARNESS_PROFILE=lite
CRITICAL_PATHS="db/*"
''', file=f)
Path('feature_list.json').write_text(json.dumps([
    dict(name='a', files_affected=['a']),
    dict(name='b', files_affected=['a', 'b']),
    dict(name='c', files_affected=['./db/a']),
    dict(name='d', files_affected=['a'], priority='P1')]))
policy = Path('docs/team-models.json')
choices = dict(light='mini', standard='normal', complex='deep')
policy.write_text(json.dumps(dict.fromkeys(['claude', 'codex', 'omniroute'], choices)))
clients = {'claude': json.dumps(dict(type='result', subtype='success', is_error=False,
           result='OK', usage=dict(input_tokens=2, cache_read_input_tokens=3,
           cache_creation_input_tokens=4, output_tokens=1), total_cost_usd=0.00042,
           modelUsage=dict(actual=dict(costBasis='list', provider='firstParty')))),
           'codex': '\n'.join(map(json.dumps, [
               dict(type='turn.started'),
               dict(type='item.completed', item=dict(type='agent_message', text='OK')),
               dict(type='turn.completed', usage=dict(input_tokens=9, cached_input_tokens=6,
                                                       output_tokens=1))]))}
for client, message in clients.items():
    exe = tmp/'bin'/client
    exe.write_text("""#!/usr/bin/env bash
case "$1" in auth|login) exit 0 ;; esac
[[ "$*" = *"--model mini"* && ! -f feature_list.json ]] || exit 1
[ "$(cat)" = "sensitive-prompt" ] || exit 1
cat <<'JSON'
""" + message + '\nJSON\n')
    exe.chmod(0o700)


def team(*args, ok=True, prompt='sensitive-prompt'):
    result = subprocess.run(['bash', 'scripts/agent-team', *args], input=prompt,
                            text=True, capture_output=True)
    assert (result.returncode == 0) == ok, (args, result.stdout, result.stderr)
    return result.stdout


def rounds():
    return [line.split('\t')[0] for line in (ledger/'rounds.tsv').read_text().splitlines()]


for name, role, expected in [('a', 'implementer', 'mini'), ('a', 'reviewer', 'deep'),
                             ('b', 'implementer', 'normal'), ('c', 'implementer', 'deep'),
                             ('d', 'spec_author', 'deep')]:
    assert team('model', name, role, 'claude').split()[0] == expected
assert 'reintento' in team('model', 'a', 'implementer', 'claude', 'relevo')
with patch.dict(os.environ, HARNESS_PROFILE='full'):
    assert team('model', 'a', 'implementer', 'claude').split()[0] == 'deep'
team('model', 'a', 'reviewer', 'agy', ok=False)
original = policy.read_text()
policy.write_text(original.replace('"mini"', '"--bad"'))
team('query', 'a', 'claude', ok=False)
policy.write_text(original)
team('query', 'a', 'claude', prompt='', ok=False)
assert not (ledger/'rounds.tsv').exists()
for name in clients:
    assert team('query', 'a', name).strip() == 'OK'
first, second = rounds()
report = team('report')
assert 'actual · 1 ronda · 9 entrada, 1 salida · list 0.00042 USD' in report
assert 'unknown · 1 ronda · 9 entrada, 1 salida · importe desconocido' in report
team('observe', first, prompt=clients['claude'])
team('observe', second, ok=False, prompt=clients['codex']+'\n{"type":"turn.started"}')
team('query', 'a', 'codex', ok=False)
assert len(rounds()) == 2
proof = dict(basis='billed', client='claude', round_id=first, receipt_id='ref-1',
             provider='anthropic', model='actual', input_tokens=9, output_tokens=1, cost_micro_usd=5)
receipt = inbox/(first+'.json')
for bad in [dict(basis='list'), dict(round_id=second), dict(input_tokens=0),
            dict(cost_micro_usd=False), dict(model='other')]:
    receipt.write_text(json.dumps(dict(proof, **bad)))
    team('report', ok=False)
    assert not (ledger/first/'usage.tsv').exists()
receipt.write_text(json.dumps(proof))
assert 'billed 0.000005 USD' in team('report')
receipt.unlink()
(ledger/first/'usage.tsv').unlink()  # corte entre la publicación del recibo y el TSV
assert team('report') == team('report')
assert (ledger/first/'usage.tsv').read_text() == '9\t1\t5\n'
duplicate = inbox/(second+'.json')
duplicate.write_text(json.dumps(dict(proof, round_id=second, client='codex')))
team('query', 'a', 'codex', ok=False)
assert len(rounds()) == 2
duplicate.unlink()
os.environ.update(OMNIROUTE_API_KEY='secret-test', HARNESS_OMNIROUTE_URL='http://example.org/v1')
team('omniroute', ok=False)
response = dict(model='actual', id='ref-2', usage=dict(prompt_tokens=52, completion_tokens=3,
                cost=0.0000033), choices=[dict(finish_reason='stop', message=dict(content='OK'))])


class Gateway(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        assert self.path == '/v1/models'
        self.send(dict(data=[dict(id='not usable'), dict(id='mini')]))

    def do_POST(self):
        assert self.path == '/v1/chat/completions'
        data = json.loads(self.rfile.read(int(self.headers['Content-Length'])))
        assert data['model'] == 'mini'
        assert data['messages'] == [dict(role='user', content='sensitive-prompt')]
        self.send(response)

    def send(self, data):
        assert self.headers['Authorization'] == 'Bearer secret-test'
        self.send_response(200)
        self.end_headers()
        self.wfile.write(json.dumps(data).encode())

    def log_message(self, *args):
        pass


with http.server.HTTPServer(('127.0.0.1', 0), Gateway) as server:
    threading.Thread(target=server.serve_forever, daemon=True).start()
    os.environ['HARNESS_OMNIROUTE_URL'] = f'http://127.0.0.1:{server.server_port}/v1'
    assert team('omniroute').strip() == 'mini'
    team('query', 'b', 'omniroute', ok=False)
    assert team('query', 'a', 'omniroute').strip() == 'OK'
    assert 'reported 0.0000033 USD' in team('report')
    assert 'reserva 105 tokens' in team('report')
    server.shutdown()

# Simular el transporte HTTPS directo. Un proxy local jamás acredita este cargo.
providers = runpy.run_path('lib/harness/providers.py')
os.environ['OPENROUTER_API_KEY'] = 'secret-test'
direct = ledger/'round.direct'
direct.mkdir()
with (ledger/'rounds.tsv').open('a') as file:
    print('round.direct\t2026-12-18\ta\tquery\topenrouter\t50\t20', file=file)
with patch('http.client.HTTPSConnection') as https, patch('sys.stdin.read', return_value='abc'):
    http_response = https.return_value.getresponse.return_value
    http_response.status = 200
    http_response.read.return_value = json.dumps(response).encode()
    providers['main']('query', 'openrouter', 'mini', str(direct))
    https.assert_called_once_with('openrouter.ai', timeout=90)
    assert https.return_value.request.call_args[0][:2] == ('POST', '/api/v1/chat/completions')
assert (direct/'usage.tsv').read_text() == '52\t3\t4\n'
assert 'billed 0.0000033 USD' in team('report')
for file in ledger.rglob('*'):
    if file.is_file():
        assert 'sensitive-prompt' not in file.read_text() and 'secret-test' not in file.read_text()
