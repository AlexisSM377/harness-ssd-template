"""Admisión cooperativa por cuenta para pasos del harness y órdenes externas."""
import fcntl
import json
import os
from pathlib import Path
import re
import secrets
import shutil
import stat
import sys
import time

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from capacity import capacity, MIB

# Plazas simultáneas y trabajos por plaza. La calidad se decide en init.sh.
PROFILES = {'off': (0, 0), 'eco': (1, 1), 'balanced': (1, 2), 'performance': (2, 4)}
THREADS = ('HARNESS_BUILD_JOBS', 'CARGO_BUILD_JOBS', 'CMAKE_BUILD_PARALLEL_LEVEL',
           'CTEST_PARALLEL_LEVEL', 'RUST_TEST_THREADS', 'GOMAXPROCS', 'DOTNET_PROCESSOR_COUNT')
ROOT = Path.home() / '.harness-workloads'
SLOTS = [ROOT / 'slot-1', ROOT / 'slot-2']


def number(name, default, maximum=999999999):
    key = 'HARNESS_RESOURCE_' + name
    value = os.getenv(key) or str(default)
    if not re.fullmatch(r'0|[1-9][0-9]{0,8}', value) or int(value) > maximum:
        raise ValueError(f'Revisa {key} (0 a {maximum})')
    return int(value)


def available_disk():
    paths = [os.getcwd(), os.getenv('TMPDIR') or '/tmp', os.getenv('HARNESS_RUN_DIR')]
    for key in ('TEAM_CACHE_DIRS', 'HARNESS_GUARD_CACHES'):
        paths.extend(os.getenv(key, '').splitlines())
    if os.getenv('HARNESS_SCCACHE') == '1':
        paths.append(os.getenv('HARNESS_SCCACHE_DIR'))
    return min(shutil.disk_usage(path).free // MIB for path in set(paths) if path)


def automatic(cpus, load, ram_margin, disk_margin, growth):
    """Escalones discretos. La carga alta por sí sola no bloquea el último trabajo."""
    for name, cores, percent, memory, space in (
        ('performance', 8, 40, 8192, 12288),
        ('balanced', 3, 65, 2048, 4096),
    ):
        slots, _ = PROFILES[name]
        if (cpus >= cores and load * 100 <= cpus * percent and ram_margin >= memory
                and disk_margin >= max(space, slots * growth)):
            return name
    return 'eco'


def running():
    """Procesos en marcha ahora mismo. Fuera de Linux solo queda la media."""
    try:
        return max(0, int(Path('/proc/loadavg').read_text().split()[3].split('/')[0]) - 1)
    except (OSError, ValueError, IndexError):
        return float('inf')


def policy(managed=0):
    """managed: trabajos ya concedidos a otras tareas del harness."""
    profile = os.getenv('HARNESS_RESOURCE_PROFILE') or 'auto'
    if profile != 'auto' and profile not in PROFILES:
        raise ValueError('HARNESS_RESOURCE_PROFILE requiere auto, off, eco, balanced o performance')
    cpus, ram = capacity()
    free = available_disk()
    load = round(os.getloadavg()[0], 2)
    min_ram, min_disk = number('RAM_MIB', 1024), number('DISK_MIB', 2048)
    growth = number('GROWTH_MIB', 1024 if profile == 'auto' else 0)
    effective = profile
    budget = cpus
    if profile == 'auto':
        # La media de un minuto aún arrastra el paso que acaba de terminar.
        others = max(0, min(load, running()) - managed)
        effective = automatic(cpus, others, (ram or 0) - min_ram, free - min_disk, growth)
        budget = max(1, cpus - 1)
    slots, jobs = PROFILES[effective]
    slots = min(slots, budget)
    jobs = alone = min(jobs, budget // max(1, slots))
    if profile == 'auto':
        # Sin otra tarea del harness: todo menos dos CPU, con 1 GiB por trabajo.
        alone = max(jobs, min(cpus - 2 - int(others), ((ram or 0) - min_ram) // 1024))
    if os.getenv('HARNESS_WORKER'):
        worker = os.getenv('WORKER_JOBS') or (str(alone) if profile == 'auto' else '1')
        if not re.fullmatch('[1-9][0-9]{0,4}', worker):
            raise ValueError('Revisa WORKER_JOBS')
        jobs, alone = min(jobs, int(worker)), min(alone, int(worker))
    # No elevar un límite positivo que ya hubiera configurado el usuario.
    for key in THREADS:
        value = os.getenv(key, '')
        if value.isdecimal() and int(value):
            jobs, alone = min(jobs, int(value)), min(alone, int(value))
    return dict(profile=profile, effective_profile=effective, jobs=jobs, alone=alone, slots=slots,
                cpus=cpus, cpu_budget=budget, load_1m=load, ram_mib=ram, disk_mib=free,
                min_ram_mib=min_ram, min_disk_mib=min_disk, growth_mib=growth,
                wait=number('WAIT_SECONDS', 60, 86400),
                max_load=number('LOAD_PERCENT', 0, 100))


def private(path, info, directory=False):
    kind = stat.S_ISDIR if directory else stat.S_ISREG
    if (not kind(info.st_mode) or info.st_uid != os.getuid() or info.st_mode & 0o077
            or (not directory and info.st_nlink != 1)):
        raise ValueError(f'Se necesita un registro privado y local en {path}')


def prepare():
    if not ROOT.is_absolute():
        raise ValueError('HOME debe ser absoluto')
    ROOT.mkdir(mode=0o700, exist_ok=True)
    private(ROOT, ROOT.lstat(), True)
    for path in SLOTS + [ROOT / 'gate']:
        fd = os.open(path, os.O_RDWR | os.O_CREAT | os.O_NOFOLLOW | os.O_NONBLOCK, 0o600)
        try:
            private(path, os.fstat(fd))
        finally:
            os.close(fd)


def pressure(p):
    free = p['disk_mib']
    need = p['min_disk_mib'] + p['slots'] * p['growth_mib']
    if free < need:
        return f'disco libre {free} MiB, se necesitan {need} MiB'
    if p['min_ram_mib'] and (p['ram_mib'] is None or p['ram_mib'] < p['min_ram_mib']):
        return f"RAM disponible {p['ram_mib']} MiB, se necesitan {p['min_ram_mib']} MiB"
    if p['max_load'] and p['load_1m'] * 100 > p['max_load'] * p['cpus']:
        return 'carga media de CPU superior a la configurada'
    return ''


def inspect(p, acquire):
    """Los descriptores 8 y 9 los abre el shell que ejecutará el paso.

    flock pertenece a la descripción abierta. Al salir este proceso, el shell
    conserva únicamente el bloqueo elegido hasta que acabe el paso.
    """
    here = os.stat('.')
    workspace = [here.st_dev, here.st_ino]
    with (ROOT / 'gate').open('rb') as gate:
        fcntl.flock(gate, fcntl.LOCK_EX | fcntl.LOCK_NB)
        busy, vacant = [], []
        for fd, path in enumerate(SLOTS, 8):
            if not os.path.samestat(os.fstat(fd), path.lstat()):
                raise ValueError('Cambió el registro de recursos')
            try:
                fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
            except BlockingIOError:
                busy.append(json.loads(path.read_text()))
            else:
                fcntl.flock(fd, fcntl.LOCK_UN)
                vacant.append((fd, path))
        if busy and p['profile'] == 'auto':
            p.update(policy(sum(task.get('granted', task['jobs']) for task in busy)))
        reason = pressure(p)
        # Solo se reserva la parte normal: otra copia puede entrar mientras tanto.
        reserved, alone = p['jobs'], p.pop('alone')
        if not busy:
            p['jobs'] = alone
        p['active'] = len(busy)
        p['busy_jobs'] = sum(task['jobs'] for task in busy)
        if p['profile'] == 'off':
            p['reason'] = 'perfil desactivado'
            return
        if acquire and any(task['lease'] == os.getenv('HARNESS_RESOURCE_LEASE') for task in busy):
            raise ValueError('Paso ya gestionado. Ejecuta el programa directamente dentro del paso')
        if any(task['workspace'] == workspace for task in busy):
            reason = 'ya hay una tarea en esta copia'
        elif len(busy) >= p['slots'] or any(task['slots'] == 1 for task in busy):
            reason = 'plazas ocupadas'
        elif p['busy_jobs'] + reserved > min([p['cpu_budget']] + [
                task.get('cpu_budget', p['cpus']) for task in busy]):
            reason = 'trabajos de CPU ya reservados'
        p['reason'] = reason
        if acquire and not reason:
            fd, path = vacant[0]
            lease = secrets.token_hex(16)
            path.write_text(json.dumps(dict(lease=lease, slots=p['slots'], jobs=reserved,
                                            granted=p['jobs'], cpu_budget=p['cpu_budget'],
                                            workspace=workspace)))
            fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
            return lease


def main(args):
    if args == ['prepare']:
        prepare()
        return
    p = policy()
    if args == ['key']:
        print(p['profile'], p['jobs'], p['slots'])
        return
    acquire = args == ['enter']
    if not acquire and args not in (['status'], ['status', '--json']):
        raise ValueError('uso: harness resources [--json]')
    deadline = time.monotonic() + (p['wait'] if acquire else 2)
    while True:
        try:
            lease = inspect(p, acquire)
            if not acquire:
                break
            if lease:
                print(p['jobs'], lease, p['slots'])
                return
            reason = p['reason']
        except BlockingIOError:
            reason = 'admisión simultánea'
        left = deadline - time.monotonic()
        if left <= 0:
            sys.exit(pause(reason))
        time.sleep(min(left, 0.25))
        p = policy()
    if '--json' in args:
        print(json.dumps(p, sort_keys=True))
    else:
        selected = p['profile']
        if selected == 'auto':
            selected += ' → ' + p['effective_profile']
        print('Recursos {selected} · {active} tareas activas · {slots} plazas · {jobs} trabajos por tarea\n'
              '{cpus} CPU · carga 1 min {load_1m} · RAM disponible {ram_mib} MiB · '
              'disco libre {disk_mib} MiB'.format(selected=selected, **p))
        print(p['reason'] or 'Hay capacidad para otra tarea')


def pause(reason):
    print('Pausa por recursos. ' + reason, file=sys.stderr)
    return 75


if __name__ == '__main__':
    try:
        main(sys.argv[1:])
    except (OSError, ValueError, KeyError, TypeError) as error:
        sys.exit(pause(str(error)))
