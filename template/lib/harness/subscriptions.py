"""Admisión local de suscripciones. No accede a facturas, claves ni APIs."""
import json
import os
from pathlib import Path
import re
import stat
import subprocess
import sys
import tempfile
import time

CLIENTS = ('claude', 'codex')
# Una variable de proveedor puede cambiar el destino aunque haya sesión iniciada.
OVERRIDES = (
    'ANTHROPIC_API_KEY', 'ANTHROPIC_AUTH_TOKEN', 'ANTHROPIC_BASE_URL',
    'CLAUDE_CODE_OAUTH_TOKEN', 'CLAUDE_CODE_USE_BEDROCK', 'CLAUDE_CODE_USE_VERTEX',
    'CLAUDE_CODE_USE_FOUNDRY', 'CLAUDE_CODE_USE_GATEWAY', 'CLAUDE_CODE_USE_ANTHROPIC_AWS',
    'OPENAI_API_KEY', 'OPENAI_BASE_URL', 'CODEX_API_KEY', 'OPENROUTER_API_KEY',
    'OMNIROUTE_API_KEY', 'AZURE_OPENAI_API_KEY', 'OPENAI_API_BASE',
)


def protected():
    policy = os.environ.get('HARNESS_SPEND_POLICY', 'subscription')
    if policy not in ('subscription', 'external'):
        raise ValueError
    return policy == 'subscription'


def unique_fields(pairs):
    data = dict(pairs)
    if len(data) != len(pairs):
        raise ValueError
    return data


def location(client, create=False):
    if client not in CLIENTS:
        raise ValueError
    base = Path.home()/'.local/state/harness/subscriptions'
    if not base.is_absolute() or Path.cwd().resolve() in (base.resolve(), *base.resolve().parents):
        raise ValueError
    if create:
        base.mkdir(parents=True, mode=0o700, exist_ok=True)
    check = base.lstat()
    if not stat.S_ISDIR(check.st_mode) or check.st_uid != os.getuid() or check.st_mode & 0o077:
        raise ValueError
    return base/(client+'.json')


def record(client, state, minutes='0'):
    # Esta orden solo registra lo comprobado por el titular. Nunca cambia la cuenta.
    if state == 'included' and re.fullmatch('[1-9][0-9]{0,3}', minutes) and int(minutes) <= 1440:
        data = dict(state=state, extra_usage=False, auto_recharge=False,
                    valid_until=int(time.time())+60*int(minutes))
    elif state == 'exhausted' and minutes == '0':
        data = dict(state=state)
    else:
        raise ValueError
    target = location(client, create=True)
    with tempfile.NamedTemporaryFile(mode='w', dir=target.parent, delete=False) as tmp:
        json.dump(data, tmp)
    os.replace(tmp.name, target)


def allowance(client):
    try:
        path = location(client)
        meta = path.lstat()
        if (not stat.S_ISREG(meta.st_mode) or meta.st_uid != os.getuid()
                or meta.st_mode & 0o077 or meta.st_size > 4096):
            return 'sin verificar'
        data = json.loads(path.read_bytes(), object_pairs_hook=unique_fields)
        if data.get('state') == 'exhausted':
            return 'agotada'
        now = int(time.time())
        if (data.get('state') == 'included' and data.get('extra_usage') is False
                and data.get('auto_recharge') is False and type(data.get('valid_until')) is int
                and now < data['valid_until'] <= now + 86400):
            return 'incluida'
    except (OSError, ValueError, AttributeError, RecursionError):
        pass
    return 'sin verificar'


def ready(client):
    if client not in CLIENTS or allowance(client) != 'incluida':
        return False
    if any(os.environ.get(key) for key in OVERRIDES):
        return False
    args = ['claude', 'auth', 'status', '--json'] if client == 'claude' else ['codex', 'login', 'status']
    try:
        with tempfile.TemporaryDirectory() as cwd:
            result = subprocess.run(args, cwd=cwd, stdin=subprocess.DEVNULL, capture_output=True,
                                    timeout=10, check=True, text=True)
        if client == 'claude':
            data = json.loads(result.stdout, object_pairs_hook=unique_fields)
            return (data.get('loggedIn') is True and data.get('authMethod') == 'claude.ai'
                    and data.get('apiProvider') == 'firstParty')
        return (result.stdout + result.stderr).strip() == 'Logged in using ChatGPT'
    except (OSError, ValueError, AttributeError, subprocess.SubprocessError):
        return False


def require_ready(client):
    if protected() and not ready(client):
        sys.exit('Pausa sin envío. Comprueba la sesión de suscripción, la cuota y las variables de API.')


def main(action, *args):
    if action == 'quota':
        if args:
            record(*args)
        print('Política de suscripción' if protected() else 'Política externa, puede generar cargos')
        for client in CLIENTS:
            print(f'{client} · cuota {allowance(client)}')
        if any(os.environ.get(k) for k in OVERRIDES):
            print('Hay variables de API o de proveedor en la terminal. Se bloquea el modo de suscripción.')
    elif action == 'overrides':
        print(*OVERRIDES)
    elif action == 'guard':
        require_ready(*args)
    elif action == 'eligible':
        candidates = [client for client in args if ready(client)]
        if not candidates:
            sys.exit('Pausa sin envío. No hay una sesión aprobada con cuota incluida verificable. Revisa team quota.')
        print(*candidates, sep='\n')
    else:
        raise ValueError


if __name__ == '__main__':
    try:
        main(*sys.argv[1:])
    except (OSError, TypeError, ValueError, RuntimeError):
        sys.exit('Usa team quota [claude|codex included MINUTOS|exhausted]. Comprueba la carpeta privada.')
