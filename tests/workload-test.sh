#!/usr/bin/env bash
# Dos proyectos independientes, la misma cuenta y ningún compilador obligatorio.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/harness-workload.XXXXXXXX")"
trap 'rm -rf "$tmp"' EXIT
export HOME="$tmp/home" XDG_CACHE_HOME="$tmp/cache" XDG_STATE_HOME="$tmp/state"
unset HARNESS_RESOURCE_LEASE HARNESS_RESOURCE_LOAD_PERCENT HARNESS_RESOURCE_GROWTH_MIB HARNESS_SUPERVISED CI
unset HARNESS_ROOT HARNESS_PROFILE HARNESS_WORKER HARNESS_BUILD_JOBS HARNESS_RESOURCE_PROFILE
unset CARGO_BUILD_JOBS CMAKE_BUILD_PARALLEL_LEVEL GOMAXPROCS WORKER_JOBS
unset DOTNET_PROCESSOR_COUNT RUST_TEST_THREADS CTEST_PARALLEL_LEVEL
mkdir "$HOME"
python3 -I "$root/tests/capacity_cases.py"
cd "$tmp"
git init -q app
bash "$root/apply-template.sh" app demo >/dev/null
git -C app add -A
git -C app -c user.name=t -c user.email=t@example.invalid commit -qm base
git clone -q --no-local app otro

python3 -I - <<'PY'
import json
import os
from pathlib import Path
import subprocess
import sys
import time

cli = ['bash', 'scripts/harness']
run = ['run', '--']
check = ['check', '--fresh']
os.environ.update(HARNESS_RESOURCE_WAIT_SECONDS='0', HARNESS_RESOURCE_RAM_MIB='0',
                  HARNESS_RESOURCE_DISK_MIB='0')


def call(args, code=0, **options):
    result = subprocess.run(cli + args, cwd='app', env={**os.environ, **options},
                            text=True, capture_output=True, timeout=30)
    ok = result.returncode != 0 if code is None else result.returncode == code
    assert ok, (args, result.returncode, result.stdout, result.stderr)
    return result.stdout


def state():
    return json.loads(call(['resources', '--json']))


data = state()
assert data['profile'] == 'auto' and data['effective_profile'] in ('eco', 'balanced', 'performance'), data
assert data['growth_mib'] == 1024
assert 1 <= data['jobs'] <= max(4, data['cpus'] - 2) and 1 <= data['slots'] <= 2
assert 'auto' in call(['resources'])
keys = ('HARNESS_BUILD_JOBS', 'CARGO_BUILD_JOBS', 'CMAKE_BUILD_PARALLEL_LEVEL',
        'CTEST_PARALLEL_LEVEL', 'RUST_TEST_THREADS', 'GOMAXPROCS', 'DOTNET_PROCESSOR_COUNT')
probe = [sys.executable, '-I', '-c', 'import os,sys;print(*(os.getenv(k, "-") for k in sys.argv[1:]))', *keys]
assert call(run + probe, CTEST_PARALLEL_LEVEL='1').split() == ['1'] * len(keys)
assert call(run + probe, HARNESS_RESOURCE_PROFILE='off').split() == ['-'] * len(keys)
assert json.loads(call(['resources', '--json'], HARNESS_RESOURCE_PROFILE='off'))['profile'] == 'off'
call(run + ['touch', 'lanzado'], 75, HARNESS_RESOURCE_GROWTH_MIB='99999999')
assert not Path('app/lanzado').exists()
call(run + cli + ['run', '--', 'touch', 'lanzado'], 75)
assert not Path('app/lanzado').exists()
print('PASS: presupuesto automático predeterminado, adaptadores, anidación y off explícito')
for profile, jobs, slots in [('performance', 4, 2), ('balanced', 2, 1), ('eco', 1, 1)]:
    os.environ['HARNESS_RESOURCE_PROFILE'] = profile
    data = state()
    assert data['profile'] == profile and 1 <= data['jobs'] <= jobs and 1 <= data['slots'] <= slots, data
    assert data['active'] == 0
assert call(run + ['printf', '<%s>', '', 'a b', '$(touch fuga)', '*']) == '<><a b><$(touch fuga)><*>'
assert not Path('app/fuga').exists()
call(run + ['bash', '-c', 'exit 23'], 23)
assert state()['active'] == 0
print('PASS: perfiles, argumentos literales y salida del comando')

marker = Path('app/lanzado')
command = run + ['touch', 'lanzado']
call(command, None, HARNESS_RESOURCE_PROFILE='turbo')
call(command, None, HARNESS_RESOURCE_WAIT_SECONDS='-1')
call(command, 75, HARNESS_RESOURCE_DISK_MIB='99999999')
call(command, 75, HARNESS_RESOURCE_RAM_MIB='99999999')
call(command, 75, HARNESS_RESOURCE_GROWTH_MIB='99999999')
call(command, 75, HARNESS_WORKER='1', HARNESS_RUN_DIR='/tmp', HARNESS_GUARD_MIN='99999999')
call(run + [sys.executable, '-I', '-c',
            'import subprocess, sys; sys.exit(subprocess.call(sys.argv[1:]))'] + cli + command, 75)
assert not marker.exists()
print('PASS: configuración inválida y reservas imposibles bloquean la tarea')

# Cancelar el lanzador debe cancelar también el proceso y liberar su plaza.
script = 'import os,time,pathlib; pathlib.Path("pid").write_text(str(os.getpid())); time.sleep(30)'
task = subprocess.Popen(cli + run + [sys.executable, '-I', '-c', script], cwd='app')
try:
    end = time.monotonic() + 15
    pid = Path('app/pid')
    while not pid.exists() or not pid.read_text():
        assert task.poll() is None and time.monotonic() < end
        time.sleep(.05)
    assert int(pid.read_text()) == task.pid
    assert state()['active'] == 1
finally:
    task.terminate()
    task.wait(timeout=5)
assert state()['active'] == 0
print('PASS: cancelación del proceso real y guardia del equipo')

# La política local de recursos no puede degradar las verificaciones de calidad.
del os.environ['HARNESS_RESOURCE_PROFILE']
config = Path('app/init.config.sh')
with config.open('a') as f:
    f.write(r"""
HARNESS_RESOURCE_PROFILE=eco
HARNESS_PROFILE=full
BUILD_CMD='echo "$HARNESS_BUILD_JOBS/$CARGO_BUILD_JOBS/$CMAKE_BUILD_PARALLEL_LEVEL/$GOMAXPROCS" >lanzado'
TEST_CMD='printf "1..1\nok 1 - caso\n" >"$HARNESS_TEST_REPORT"'
LINT_CMD=true
FORMAT_CMD=true
TYPECHECK_CMD=true
AUDIT_CMD=true
""")

hold = """
import pathlib, time
pathlib.Path('listo').touch()
end = time.monotonic() + 60
while not pathlib.Path('salir').exists():
    if time.monotonic() > end:
        raise SystemExit(1)
    time.sleep(.05)
"""
env = dict(os.environ, HARNESS_RESOURCE_PROFILE='eco')
worker = subprocess.Popen(cli + run + [sys.executable, '-I', '-c', hold], cwd='otro', env=env)
try:
    end = time.monotonic() + 15
    while not Path('otro/listo').exists():
        assert worker.poll() is None and time.monotonic() < end, 'el primer proyecto no arrancó'
        time.sleep(.05)
    assert state()['active'] == 1
    call(command, 75)
    call(check, 75)
    assert not marker.exists()
finally:
    Path('otro/salir').touch()
    assert worker.wait(timeout=10) == 0
assert state()['active'] == 0
assert 'Pruebas acreditadas: 1' in call(check)
assert marker.read_text().strip() == '1/1/1/1'
config.write_text(config.read_text().replace('HARNESS_RESOURCE_PROFILE=eco', ''))
assert state()['profile'] == 'auto'
assert 'Pruebas acreditadas: 1' in call(check)
jobs = marker.read_text().strip().split('/')
assert len(set(jobs)) == 1 and 1 <= int(jobs[0]) <= max(4, os.cpu_count() - 2)
print('PASS: full conserva sus seis controles con ajuste automático')
with config.open('a') as f:
    f.write('AUDIT_CMD=""\n')
assert 'audit' in call(check, None).lower()
print('PASS: exclusión entre proyectos, liberación y check full con recursos eco')
# Los recibos solo se reutilizan con la misma política de trabajos.
other = Path('otro/init.config.sh')
with other.open('a') as f:
    f.write('''
HARNESS_PROFILE=eco
TEST_CMD='echo "$HARNESS_BUILD_JOBS" >>../contador; printf "1..1\\nok 1 - caso\\n" >"$HARNESS_TEST_REPORT"'
''')
for profile in ('eco', 'eco', 'balanced', 'balanced'):
    subprocess.run(cli + ['check'], cwd='otro', check=True, stdout=subprocess.DEVNULL, timeout=30,
                   env=dict(os.environ, HARNESS_RESOURCE_PROFILE=profile))
assert len(Path('contador').read_text().splitlines()) == 2
print('PASS: el perfil de recursos forma parte del recibo')

# Con auto la concesión sigue a la carga: no puede obligar a repetir lo probado.
workload = Path('otro/lib/harness/workload.py')
source = workload.read_text()
decision = 'automatic(cpus, others, (ram or 0) - min_ram, free - min_disk, growth)'
assert source.count('effective = ' + decision) == 1
workload.write_text(source.replace('effective = ' + decision, "effective = os.environ['CONCESION']"))
Path('contador').unlink()
for granted in ('performance', 'eco', 'balanced'):
    subprocess.run(cli + ['check'], cwd='otro', check=True, stdout=subprocess.DEVNULL, timeout=30,
                   env=dict(os.environ, HARNESS_RESOURCE_PROFILE='auto', CONCESION=granted))
assert len(Path('contador').read_text().splitlines()) == 1, 'la carga invalidó el recibo'
print('PASS: con auto, un cambio de carga conserva el recibo')

# Una tarea sola usa casi todo el equipo y no impide entrar a otra copia.
for name in ('app', 'otro'):
    path = Path(name, 'lib/harness/workload.py')
    fixed = source.replace('cpus, ram = capacity()', 'cpus, ram = 16, 32768')
    fixed = fixed.replace('others = max(0, min(load, running()) - managed)', 'others = 0')
    fixed = fixed.replace('free = available_disk()', 'free = 65536')
    assert fixed.count('16, 32768') == fixed.count('others = 0') == fixed.count('free = 65536') == 1
    path.write_text(fixed)
for name in ('listo', 'salir'):
    Path('otro', name).unlink()
os.environ['HARNESS_RESOURCE_PROFILE'] = 'auto'
show = [sys.executable, '-I', '-c', 'import os; print(os.environ["RUST_TEST_THREADS"])']
assert state()['jobs'] == 14 and call(run + show).strip() == '14'
worker = subprocess.Popen(cli + run + [sys.executable, '-I', '-c', hold], cwd='otro')
try:
    end = time.monotonic() + 15
    while not Path('otro/listo').exists():
        assert worker.poll() is None and time.monotonic() < end, 'la primera copia no arrancó'
        time.sleep(.05)
    data = state()
    assert (data['active'], data['busy_jobs'], data['jobs'], data['reason']) == (1, 4, 4, ''), data
    assert call(run + show).strip() == '4'
finally:
    Path('otro/salir').touch()
    assert worker.wait(timeout=10) == 0
print('PASS: una tarea sola usa casi todas las CPU y otra copia puede entrar')
PY
