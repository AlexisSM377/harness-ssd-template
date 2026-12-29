"""Compara dos versiones del harness con las mismas tareas y un agente real.

Sin --run solo enseña el plan. Con --run gasta cuota: cada intento es una sesión.
"""
import argparse
import json
import os
from pathlib import Path
import re
import shutil
import signal
import subprocess
import sys
import tempfile
import time

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[1]
TASKS = ROOT/'evals/tasks'
PROMPT = '''Eres el leader de este proyecto. Sigue AGENTS.md y .claude/agents/leader.md.
La feature «{name}» ya tiene la spec aprobada. Impleméntala, revísala y ciérrala como done.
Trabaja sin equipo externo (agent-team) y sin hacer preguntas. No publiques en main ni hagas push.
'''
SPEC = '''---
feature: "{name}"
status: approved
---

# Requisitos

## Requisitos funcionales

{requirements}

## Aprobación

- [x] Aprobado por humano (fecha: 2026-01-01)
'''
TRACE = '''# Trazabilidad

| Requisito | Test (archivo::nombre) | Commit (hash + mensaje) |
|---|---|---|
{rows}
'''
NO_INSTALL = '''case " $* " in *" --install "*)
  echo 'setup-tools: en una eval no se instalan herramientas. Sigue sin ellas' >&2; exit 1 ;;
esac
'''


def run(*args, cwd, **options):
    return subprocess.run(args, cwd=cwd, check=True, capture_output=True, text=True,
                          stdin=subprocess.DEVNULL, **options).stdout.strip()


def clean_env():
    env = {k: v for k, v in os.environ.items() if not k.startswith(('HARNESS_', 'TEAM_', 'GIT_'))}
    return {**env, 'PYTHONDONTWRITEBYTECODE': '1'}


def prepare(source, task, place):
    """Proyecto nuevo con el harness de esa versión y la spec aprobada."""
    info = json.loads((task/'task.json').read_text(encoding='utf8'))
    name = task.name
    shutil.copytree(task/'repo', place)
    env = clean_env()
    run('git', 'init', '-q', '-b', 'main', cwd=place, env=env)
    run('git', 'config', 'user.name', 'eval', cwd=place, env=env)
    run('git', 'config', 'user.email', 'eval@example.invalid', cwd=place, env=env)
    run('git', 'config', 'commit.gpgsign', 'false', cwd=place, env=env)
    run('bash', str(source/'apply-template.sh'), str(place), name, cwd=source, env=env)
    # Una eval no cambia el equipo de quien la lanza, y lo instalado en A favorecería a B.
    installer = place/'scripts/setup-tools'
    shebang, rest = installer.read_text(encoding='utf8').split('\n', 1)
    installer.write_text(shebang+'\n'+NO_INSTALL+rest, encoding='utf8')
    config = place/'init.config.sh'
    config.write_text(config.read_text(encoding='utf8')
                      + "\nTEST_CMD='python3 -m unittest discover -s tests'\n", encoding='utf8')
    spec = place/'specs'/name
    spec.mkdir(parents=True)
    requirements = info['requirements']
    (spec/'requirements.md').write_text(SPEC.format(
        name=name, requirements='\n'.join(f'- **R{n}**: {r}' for n, r in enumerate(requirements, 1))),
        encoding='utf8')
    (spec/'traceability.md').write_text(TRACE.format(
        rows='\n'.join(f'| R{n} | pendiente | pendiente |' for n in range(1, len(requirements)+1))),
        encoding='utf8')
    (place/'feature_list.json').write_text(json.dumps([{
        'id': 1, 'name': name, 'status': 'spec_ready', 'description': info['description'],
        'files_affected': info['files']}], ensure_ascii=False, indent=2)+'\n', encoding='utf8')
    status = place/'STATUS.md'
    text = status.read_text(encoding='utf8')
    if '0/0' not in text:
        raise ValueError('STATUS.md de la plantilla cambió de formato')
    status.write_text(text.replace('0/0', '0/1', 1), encoding='utf8')
    # Proyecto desechable: quien escribe la eval aprueba conservar lo que hay.
    for document, state in (('docs/product.md', 'skipped'), ('docs/stack.md', 'kept')):
        path = place/document
        text = re.sub(r'^status:.*$', f'status: {state}', path.read_text(encoding='utf8'), count=1, flags=re.M)
        text = re.sub(r'- \[ \] Aprobado por humano \(fecha: [^)]*\)',
                      '- [x] Aprobado por humano (fecha: 2026-01-01)', text, count=1)
        path.write_text(text, encoding='utf8')
    # Se prueba como si ya estuviera en curso: un control sin preparar pararía al agente
    # y la eval mediría el proyecto de prueba, no la tarea.
    listing = place/'feature_list.json'
    ready = listing.read_text(encoding='utf8')
    listing.write_text(ready.replace('"spec_ready"', '"in_progress"'), encoding='utf8')
    run('bash', 'init.sh', cwd=place, env=env)
    listing.write_text(ready, encoding='utf8')
    run('git', 'add', '-A', cwd=place, env=env)
    run('git', 'commit', '-qm', 'Inicio', cwd=place, env=env)
    run('git', 'switch', '-qc', f'feat/{name}', cwd=place, env=env)


def accepted(task, place):
    """El criterio nunca está en la copia del agente."""
    result = subprocess.run([sys.executable, '-I', str(task/'check.py'), str(place)],
                            cwd=place, env=clean_env(), capture_output=True, text=True,
                            stdin=subprocess.DEVNULL, timeout=60)
    return result.returncode == 0, (result.stdout+result.stderr)[-600:]


def usage(output):
    """Tokens y coste del cliente. Lo que no declare queda sin dato, nunca en cero."""
    try:
        data = json.loads(output)
        models = data.get('modelUsage') or {}
        # La lectura de caché cuesta otra tarifa: se refleja en el coste, no en los tokens.
        tokens = sum(m['inputTokens']+m['outputTokens']+m['cacheCreationInputTokens']
                     for m in models.values()) if models else None
        return tokens, data.get('total_cost_usd'), not data.get('is_error')
    except (ValueError, KeyError, TypeError, AttributeError):
        return None, None, True


def attempt(command, task, place, limit):
    start = time.monotonic()
    process = subprocess.Popen(command, cwd=place, env=clean_env(), text=True, start_new_session=True,
                               stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    try:
        output, errors = process.communicate(PROMPT.format(name=task.name), timeout=limit)
        finished = process.returncode == 0
    except subprocess.TimeoutExpired:
        os.killpg(process.pid, signal.SIGKILL)
        output, errors = process.communicate()
        finished = False
    except BaseException:
        os.killpg(process.pid, signal.SIGKILL)
        process.wait()
        raise
    tokens, cost, healthy = usage(output)
    try:
        passed, detail = accepted(task, place)
    except subprocess.TimeoutExpired:
        passed, detail = False, 'la comprobación no terminó'
    log = place/'.agent-team/rejections.tsv'
    rejections = [line.split('\t')[2] for line in log.read_text(encoding='utf8').splitlines()] if log.is_file() else []
    features = json.loads((place/'feature_list.json').read_text(encoding='utf8'))
    return {'seconds': round(time.monotonic()-start), 'tokens': tokens, 'cost_usd': cost,
            # Decir «done» con el criterio fallando es el error que más importa.
            'claimed': any(f.get('status') == 'done' for f in features),
            'accepted': finished and healthy and passed, 'finished': finished and healthy,
            'retries': len(rejections), 'causes': rejections,
            'detail': '' if passed else detail}, output+('\n[stderr]\n'+errors if errors else '')


def summary(rows, names):
    for variant in 'AB':
        mine = [r for r in rows if r['variant'] == variant]
        ok = sum(r['accepted'] for r in mine)
        false = sum(r['claimed'] and not r['accepted'] for r in mine)
        costs = [r['cost_usd'] for r in mine]
        cost = f'{sum(costs):.2f} USD' if None not in costs else 'coste desconocido'
        print(f'{variant} ({names[variant]}): {ok}/{len(mine)} aceptadas · {false} dadas por hechas sin estarlo · '
              f'{sum(r["retries"] for r in mine)} rechazos · {sum(r["seconds"] for r in mine)} s · {cost}')
    results = {}
    for r in rows:
        results.setdefault(r['task'], {'A': 0, 'B': 0})[r['variant']] += r['accepted']
    for task, score in results.items():
        if score['A'] != score['B']:
            print(f'  {task}: {"mejora" if score["B"] > score["A"] else "EMPEORA"} ({score["A"]} → {score["B"]})')
    if len(rows) < 30:
        print('Muestra pequeña: una diferencia de una o dos tareas puede ser azar. Repite con --trials.')


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('--a', default='main', help='versión de referencia (rama, etiqueta o commit)')
    parser.add_argument('--b', default='HEAD', help='versión que se evalúa. Solo cuenta lo que está en un commit')
    parser.add_argument('--task', action='append', help='solo esta tarea. Se puede repetir')
    parser.add_argument('--trials', type=int, default=1)
    parser.add_argument('--model', default='sonnet')
    parser.add_argument('--budget-usd', type=float, default=3, help='tope por sesión que se pasa a claude')
    parser.add_argument('--timeout', type=int, default=1800, help='segundos por sesión')
    parser.add_argument('--run', action='store_true', help='lanzar los agentes. Gasta cuota')
    parser.add_argument('command', nargs='*', help='después de --: otro cliente. Recibe el encargo por la entrada estándar')
    options = parser.parse_args()
    known = sorted(p.name for p in TASKS.iterdir() if (p/'task.json').is_file())
    chosen = options.task or known
    if set(chosen) - set(known) or options.trials < 1 or options.timeout < 1 or options.budget_usd <= 0:
        parser.error('tareas disponibles: '+', '.join(known)+'. Los límites deben ser positivos')
    commits = {v: run('git', 'rev-parse', '--verify', '--end-of-options', ref+'^{commit}', cwd=ROOT)
               for v, ref in (('A', options.a), ('B', options.b))}
    names = {'A': options.a, 'B': options.b}
    command = options.command or [
        'claude', '-p', '--output-format', 'json', '--model', options.model, '--no-session-persistence',
        # Solo los ajustes del proyecto: los personales cambiarían el resultado.
        '--setting-sources', 'project', '--permission-mode', 'acceptEdits',
        '--allowedTools', 'Bash(bash scripts/*),Bash(./init.sh:*),Bash(python3:*),Bash(git status:*),Bash(git diff:*),Bash(git log:*),Bash(git add:*),Bash(git commit:*)',
        '--max-budget-usd', str(options.budget_usd)]
    sessions = len(chosen)*options.trials*2
    ceiling = '' if options.command else f', hasta {sessions*options.budget_usd:.0f} USD'
    print(f'{sessions} sesiones: {len(chosen)} tareas × {options.trials} × 2 versiones '
          f'({commits["A"][:7]} y {commits["B"][:7]}){ceiling}')
    print('Orden: '+' '.join(command))
    if not options.run:
        print('No se lanzó nada. Añade --run para ejecutarlas.')
        return
    if commits['A'] == commits['B']:
        parser.error('A y B son el mismo commit')
    if not shutil.which(command[0]):
        parser.error(f'no se encuentra {command[0]}')
    results = ROOT/'evals/results'/time.strftime('%Y%m%d-%H%M%S')
    results.mkdir(parents=True)
    rows = []
    with tempfile.TemporaryDirectory(prefix='harness-evals.') as temporary:
        base = Path(temporary)
        for variant, commit in commits.items():
            (base/variant).mkdir()
            run('git', 'archive', '--format=tar', '-o', str(base/'source.tar'), commit, cwd=ROOT)
            run('tar', 'xf', str(base/'source.tar'), cwd=base/variant)
        for trial in range(1, options.trials+1):
            for number, name in enumerate(chosen):
                # Alternar el orden reparte el efecto de la hora y de la carga.
                for variant in 'AB' if (trial+number) % 2 else 'BA':
                    place = base/'work'/name
                    prepare(base/variant, TASKS/name, place)
                    row, output = attempt(command, TASKS/name, place, options.timeout)
                    row = {'client': Path(command[0]).name, 'model': options.model if not options.command else 'propio',
                           'profile': 'sin-fijar', 'skill': 'harness', 'task': name,
                           'base': f'{commits["A"][:7]}-{commits["B"][:7]}', 'trial': str(trial),
                           'variant': variant, **row}
                    rows.append(row)
                    with (results/'results.jsonl').open('a', encoding='utf8') as stream:
                        stream.write(json.dumps(row, ensure_ascii=False)+'\n')
                    (results/f'{name}-{trial}-{variant}.log').write_text(output, encoding='utf8')
                    shutil.rmtree(place)
                    print(f'{name} {variant} intento {trial}: {"aceptada" if row["accepted"] else "NO"} · {row["seconds"]} s',
                          flush=True)
    summary(rows, names)
    print(f'Detalle: {results}')


if __name__ == '__main__':
    try:
        main()
    except subprocess.CalledProcessError as error:
        sys.exit(f'Falló {error.cmd[0]} {error.cmd[1]}: {(error.stderr or error.stdout or "")[-800:]}')
