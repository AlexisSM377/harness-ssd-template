"""Arranque de OpenCode, Kilo y Antigravity con un modelo concreto y sus límites.

La configuración viaja en una variable del panel: no se tocan los ajustes del
usuario. La clave se queda en un archivo privado y el cliente la lee de ahí, así
que no aparece en el entorno, en los argumentos ni en el proyecto.
"""
import getpass
import json
import os
from pathlib import Path
import re
import shutil
import socket
import stat
import sys
import urllib.error
import urllib.request

sys.dont_write_bytecode = True
# Modelos que cubre una cuota incluida. Fuera de esta lista puede haber cargos.
# OpenCode va con su suscripción Go. OmniRoute se usa solo desde Kilo.
INCLUDED = {'opencode': ('opencode-go/',), 'kilo': ('omniroute/',)}
# Pueden estar varias veces en el equipo (opencode2, opencode3), cada una con su modelo.
REPEATABLE = tuple(INCLUDED)
VARIABLES = {'opencode': 'OPENCODE_CONFIG_CONTENT', 'kilo': 'KILO_CONFIG_CONTENT'}
MODEL = r'[A-Za-z0-9][A-Za-z0-9_./:+-]{0,159}'
KEY = '.local/state/harness/omniroute.key'
# Lo que un agente del equipo nunca hace. Kilo, además, preguntaría antes de cada
# orden de terminal y el equipo se pararía: se le permite el resto. Sigue
# preguntando por .env y otras carpetas.
FORBIDDEN = ('git push', 'sudo', 'npx skills', 'npx -y skills', 'pnpm dlx skills')
IMAGES = ('docker build', 'docker buildx', 'docker compose build', 'podman build')


def forbidden():
    """Las imágenes solo se construyen si el humano activó el despliegue."""
    return FORBIDDEN + (() if os.environ.get('HARNESS_DEPLOY') == '1' else IMAGES)


def base(client):
    """opencode2 → opencode. Solo los clientes que admiten varias instancias."""
    match = re.fullmatch(r'([a-z]+)[2-9]', client)
    return match[1] if match and match[1] in REPEATABLE else client


def covered(client, model):
    prefixes = INCLUDED.get(base(client))
    return prefixes is None or model.startswith(prefixes)


def address():
    url = os.environ.get('HARNESS_OMNIROUTE_URL') or 'http://127.0.0.1:20128/v1'
    match = re.fullmatch(r'http://127\.0\.0\.1:([0-9]{1,5})/v1/?', url)
    if not match or not 0 < int(match[1]) <= 65535:
        raise ValueError
    return int(match[1])


def missing():
    """Lo que falta para poder usar OmniRoute. No envía nada."""
    found = []
    try:
        meta = (Path.home()/KEY).lstat()
        if not stat.S_ISREG(meta.st_mode) or meta.st_uid != os.getuid() or meta.st_mode & 0o077:
            raise OSError
    except OSError:
        found.append('Falta la clave de OmniRoute. Guárdala con: bash scripts/harness omniroute key')
    try:
        socket.create_connection(('127.0.0.1', address()), timeout=2).close()
    except (OSError, ValueError):
        found.append('OmniRoute no responde en 127.0.0.1. Arráncalo con: '
                     'OMNIROUTE_SERVER_HOST=127.0.0.1 REQUIRE_API_KEY=true omniroute')
    return found


def problem(model):
    """Por qué no se puede usar OmniRoute ahora, o cadena vacía."""
    if not model.startswith('omniroute/'):
        return ''
    if os.environ.get('HARNESS_OMNIROUTE') != '1':
        return ('OmniRoute es opcional y está desactivado en este proyecto. '
                'Actívalo con: bash scripts/harness omniroute on')
    return next(iter(missing()), '')


def status():
    """Los pasos que quedan, para una persona que acaba de activarlo."""
    steps = [f'Instala {name}: npm install -g {package}'
             for order, name, package in (('omniroute', 'OmniRoute', 'omniroute'),
                                          ('kilo', 'Kilo Code', '@kilocode/cli'))
             if not shutil.which(order)]
    steps += reversed(missing())  # La clave se crea en su panel: primero, arrancarlo
    try:
        team = Path('.claude/agent-team.md').read_text(encoding='utf8')
    except OSError:
        steps.append('Crea el equipo y marca kilo: bash scripts/harness team propose')
    else:
        if not re.search(r'^\|\s*\[[xX]\]\s*\|\s*kilo\s*\|', team, re.M):
            steps.append('Marca kilo en .claude/agent-team.md, o añade la fila: | [x] | kilo | |')
    if not steps:
        return ['Todo listo: Kilo Code participa cuando declares su cuota (harness team quota).']
    return ['Falta:'] + [f'  {number}. {step}' for number, step in enumerate(steps, 1)]


def warnings():
    """OmniRoute escucha en toda la red y sin clave si no se le dice otra cosa."""
    port, found = address(), []
    direct = urllib.request.build_opener(urllib.request.ProxyHandler({}))
    try:
        direct.open(f'http://127.0.0.1:{port}/v1/models', timeout=5).close()
        found.append('responde sin pedir clave (arráncalo con REQUIRE_API_KEY=true)')
    except urllib.error.HTTPError:
        pass
    try:
        # Conectar un socket UDP solo elige la interfaz: no envía ningún paquete.
        with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as probe:
            probe.connect(('192.0.2.1', 9))
            host = probe.getsockname()[0]
        if not host.startswith('127.'):
            socket.create_connection((host, port), timeout=2).close()
            found.append('acepta conexiones de toda la red (arráncalo con OMNIROUTE_SERVER_HOST=127.0.0.1)')
    except OSError:
        pass
    return found


def compression():
    """RTK recorta registros de pruebas y compilación y conserva los fallos."""
    value = os.environ.get('HARNESS_OMNIROUTE_COMPRESSION') or 'engine:rtk'
    if not re.fullmatch(r'[A-Za-z0-9][A-Za-z0-9 _:.-]{0,63}', value):
        raise ValueError
    return value


def config(client, model=''):
    if client not in VARIABLES or (model and not re.fullmatch(MODEL, model)):
        raise ValueError
    data = {'model': model} if model else {}
    # A OpenCode, que no pregunta, solo se le añaden prohibiciones.
    allowed = {'*': 'allow'} if client == 'kilo' else {}
    data['permission'] = {'bash': {**allowed, **{order+'*': 'deny' for order in forbidden()}}}
    provider, _, name = model.partition('/')
    if client == 'kilo' and provider == 'omniroute' and name:
        data['provider'] = {'omniroute': {
            'npm': '@ai-sdk/openai-compatible', 'name': 'OmniRoute',
            'options': {'baseURL': f'http://127.0.0.1:{address()}/v1', 'apiKey': '{file:~/'+KEY+'}',
                        'headers': {'x-omniroute-compression': compression()}},
            'models': {name: {'name': name, 'limit': {'context': 128000, 'output': 16000}}}}}
    return VARIABLES[client]+'='+json.dumps(data, separators=(',', ':'))


def antigravity(folder):
    """Ajustes de esta sesión: sin créditos de pago ni órdenes prohibidas. No se guardan."""
    data = {'useG1Credits': False,
            'permissions': {'deny': [f'command({order})' for order in forbidden()]}}
    # Si el humano ya confía en el proyecto, su copia de trabajo hereda esa confianza.
    try:
        saved = json.loads((Path.home()/'.gemini/antigravity-cli/settings.json').read_text(encoding='utf8'))
        trusted = saved.get('trustedWorkspaces') or []
        project = Path.cwd().resolve()
        if any(Path(item).resolve() in (project, *project.parents) for item in trusted):
            data['trustedWorkspaces'] = [*trusted, str(Path(folder).resolve())]
        for rule in (saved.get('permissions') or {}).get('deny') or []:
            data['permissions']['deny'].append(rule)
        for name in ('allow', 'ask'):
            rules = (saved.get('permissions') or {}).get(name)
            if rules:
                data['permissions'][name] = rules
    except (OSError, ValueError, TypeError, AttributeError):
        pass
    return json.dumps(data, separators=(',', ':'), ensure_ascii=False)


def save_key(raw):
    key = raw.strip()
    if not re.fullmatch(r'[!-~]{8,512}', key):
        raise ValueError
    target = Path.home()/KEY
    if Path.cwd().resolve() in target.resolve().parents:
        raise ValueError
    target.parent.mkdir(parents=True, mode=0o700, exist_ok=True)
    temporary = target.with_suffix('.new')
    temporary.unlink(missing_ok=True)
    with open(os.open(temporary, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600), 'w') as file:
        file.write(key)
    os.replace(temporary, target)


def main(action, *args):
    if action == 'config':
        print(config(*args))
    elif action == 'antigravity':
        print(antigravity(*args))
    elif action == 'check':
        reason = problem(*(args or ('omniroute/auto',)))
        if reason:
            sys.exit(reason)
        print('OK OmniRoute responde y hay una clave guardada. No se envió ninguna petición a un modelo.')
        for text in warnings():
            print('AVISO OmniRoute '+text)
    elif action == 'status':
        print(*status(), sep='\n')
    elif action == 'key':
        save_key(getpass.getpass('Pega la clave y pulsa Intro (no se verá): ')
                 if sys.stdin.isatty() else sys.stdin.read(1024))
        print('Clave guardada en ~/'+KEY+', legible solo por ti.')
    else:
        raise ValueError


if __name__ == '__main__':
    try:
        main(*sys.argv[1:])
    except (EOFError, KeyboardInterrupt):
        sys.exit('\nCancelado. No se guardó ninguna clave.')
    except (OSError, ValueError, TypeError):
        sys.exit('No se pudo preparar OmniRoute. Revisa el modelo, HARNESS_OMNIROUTE_URL y la clave.')
