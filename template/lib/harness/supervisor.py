"""Supervisa solo el grupo de procesos que lanza, sin retirar archivos."""
import os
from pathlib import Path
import re
import shutil
import signal
import stat
import subprocess
import sys
import tempfile
import time

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from artifacts import allocated as tree_bytes, identity, inspect_run, owned

MIB = 1024 * 1024
ADAPTER_EXIT_GRACE = 0.15
RESOURCE_ERRORS = (ValueError, OSError, KeyError, subprocess.SubprocessError)


def amount(name):
    value = os.environ.get(name, '0')
    if not re.fullmatch(r'0|[1-9][0-9]{0,8}', value):
        raise ValueError(name)
    return int(value)


def allocated(path):
    output = subprocess.check_output(['du', '-skx', str(path)], timeout=30)
    return int(output.split()[0]) * 1024


def peak(directory, key='peak-mib'):
    path = directory / key
    if not os.path.lexists(path):
        return 0
    if owned(path).st_size > 12:
        raise ValueError('pico de disco inválido')
    number = int(path.read_text())
    if not 0 <= number < 10**9:
        raise ValueError('pico de disco inválido')
    return number


def save_peak(directory, key, size):
    current = (size + MIB - 1) // MIB
    if current > peak(directory, key):
        with tempfile.NamedTemporaryFile(dir=directory, mode='w', delete=False) as tmp:
            tmp.write(str(current))
        os.replace(tmp.name, directory / key)


def forecast(path=None, floor=0):
    """El proyecto limita el historial. Cada volumen y fase conserva sus últimas 20 muestras."""
    volume = Path(path).stat().st_dev if path is not None else None
    recent = {}
    for directory in Path.cwd().joinpath('.agent-team/runs').glob('run.*'):
        if (directory / 'closed').is_dir() and (directory / 'peak-mib').exists():
            inspect_run(directory)
            stamp = owned(directory / 'closed', True).st_mtime
            samples = list(directory.glob(f'peak-volume-{volume}-*')) if volume is not None else []
            if not samples:
                # Conservar el máximo combinado para registros antiguos o volúmenes
                # sin medición propia, incluidos los de cachés y temporales.
                recent.setdefault('total', []).append((stamp, peak(directory)))
            for entry in samples:
                recent.setdefault(entry.name, []).append((stamp, peak(directory, entry.name)))
    high = max((n for series in recent.values() for _, n in sorted(series)[-20:]), default=0)
    return max(floor, (high * 5 + 3) // 4)


def phase(command):
    # Identificar los comandos del supervisor sin registrar sus argumentos.
    if command[:2] == ['bash', 'init.sh']:
        return 'check'
    if command[:5] == ['bash', '-e', '-o', 'pipefail', '-c']:
        return 'install'
    return 'other'


class Monitor:
    def __init__(self, command):
        self.phase = phase(command)
        self.minimum = amount('HARNESS_GUARD_MIN')
        self.tree = amount('HARNESS_GUARD_TREE')
        self.output = amount('HARNESS_GUARD_OUTPUT')
        self.learn = amount('HARNESS_GUARD_LEARN')
        self.run = Path(os.environ['HARNESS_RUN_DIR']).parent
        self.root, _, self.target = inspect_run(self.run)
        if str(self.target) != os.environ['HARNESS_RUN_DIR']:
            raise ValueError('salida ajena')
        self.volumes = [Path.cwd(), self.root, self.target, Path(os.getenv('TMPDIR') or '/tmp')]
        self.volumes += [Path(p) for p in os.getenv('HARNESS_GUARD_CACHES', '').splitlines() if p]

    def sample(self):
        inspect_run(self.run)
        for path in self.volumes:
            if self.minimum and shutil.disk_usage(path).free < self.minimum * MIB:
                raise ValueError('espacio libre por debajo del mínimo en ' + str(path))
        tree = allocated(Path.cwd()) if self.tree or self.learn else 0
        out = allocated(self.target) if self.output or self.learn else 0
        if self.learn:
            # La salida puede estar dentro de la copia o en otro volumen.
            tree_dev = Path.cwd().stat().st_dev
            out_dev = self.target.stat().st_dev
            by_device = {tree_dev: tree}
            if out_dev != tree_dev or Path.cwd() not in self.target.parents:
                by_device[out_dev] = by_device.get(out_dev, 0) + out
            save_peak(self.run, 'peak-mib', sum(by_device.values()))
            for device, size in by_device.items():
                save_peak(self.run, f'peak-volume-{device}-{self.phase}', size)
        if self.tree and tree > self.tree * MIB:
            raise ValueError('se superó TEAM_WORKTREE_LIMIT_MIB')
        if self.output and out > self.output * MIB:
            raise ValueError('se superó TEAM_OUTPUT_LIMIT_MIB')


class HookMonitor:
    """Presupuesto de informes y parches retenidos de todos los intentos."""

    def __init__(self, work):
        self.work = Path(work)
        self.minimum = amount('HARNESS_GUARD_MIN')
        self.limit = amount('HARNESS_GUARD_HOOK_OUTPUT')

    def usage(self):
        # Medir de nuevo en cada muestra. Un informe anterior puede haber
        # cambiado o haberse archivado desde la última ejecución.
        for run in self.work.iterdir():
            if not run.name.startswith('hooks.'):
                continue
            if run.is_symlink() or not run.is_dir():
                continue
            run_id = identity(owned(run, True))
            for name in ('indice.patch', 'archivos.patch'):
                patch = run / name
                if os.path.lexists(patch):
                    yield patch, owned(patch).st_blocks * 512
            path = run / 'informes'
            if os.path.lexists(path):
                folder_id = identity(owned(path, True))
                # Igual que du -skx por carpeta, incluidos los enlaces físicos
                # y el redondeo al KiB de cada resultado.
                size = tree_bytes(path, set(), set())
                if identity(owned(path, True)) != folder_id:
                    raise ValueError('cambió el directorio de informes de hooks')
                yield path, ((size + 1023) // 1024) * 1024
            if identity(owned(run, True)) != run_id:
                raise ValueError('cambió el directorio del hook')

    def sample(self):
        owned(self.work, True)
        if self.minimum and shutil.disk_usage(self.work).free < self.minimum * MIB:
            raise ValueError('espacio libre por debajo del mínimo para los hooks')
        if not self.limit:
            return
        reports = list(self.usage())
        total = sum(size for _, size in reports)
        if total >= self.limit * MIB:
            for path, size in reports:
                if path.name != 'informes':
                    print(f'{path}: {size // 1024} KiB', file=sys.stderr)
                    continue
                owned(path, True)
                for item in path.iterdir():
                    info = item.lstat()
                    size = tree_bytes(item, set(), set()) if stat.S_ISDIR(info.st_mode) else info.st_blocks * 512
                    print(f'{item}: {(size + 1023) // 1024} KiB', file=sys.stderr)
            raise ValueError(f'TEAM_HOOK_OUTPUT_LIMIT_MIB={self.limit}, {total // 1024} KiB acumulados. '
                             'Archiva los informes o los pares de parches fuera de .agent-team antes de reintentar.')


def group_state(pgid):
    """El líder sigue sin recoger. Los zombis ya no pueden escribir."""
    rows = subprocess.check_output(['/bin/ps', '-ax', '-o', 'pgid=', '-o', 'pid=', '-o', 'stat='],
                                   timeout=10).splitlines()
    if not rows:
        raise ValueError('no se pudo consultar el grupo supervisado')
    active = leader = False
    for row in rows:
        group, pid, state = row.split()
        if int(group) == pgid and not state.startswith(b'Z'):
            active = True
            leader |= int(pid) == pgid
    return active, leader


def stop_group(pid, grace=0.4):
    for sig in (signal.SIGTERM, signal.SIGKILL):
        try:
            os.killpg(pid, sig)
        except ProcessLookupError:
            return
        except PermissionError:
            if not group_state(pid)[0]:
                return
            raise
        # Un ps lento no debe prolongar el plazo de los hijos que ignoran
        # TERM. El líder sigue sin recoger hasta confirmar la retirada.
        if sig == signal.SIGTERM and grace <= 0.1:
            time.sleep(grace)
            continue
        until = time.monotonic() + grace
        while group_state(pid)[0]:
            if sig == signal.SIGTERM and time.monotonic() >= until:
                break
            time.sleep(0.05)
        else:
            return


def retire_stages(session):
    """El líder es el lector activo o un proceso aún sin recoger."""
    if session <= 1 or (os.getsid(0) == session and os.getpid() != session):
        raise ValueError('sesión de etapas sin verificar')
    deadline = time.monotonic() + 5
    while True:
        rows = subprocess.check_output(['/bin/ps', '-ax', '-o', 'pid=', '-o', 'stat='],
                                       timeout=10).splitlines()
        if not rows:
            raise ValueError('no se pudo consultar la sesión del adaptador')
        active = False
        for row in rows:
            number, state = row.split()
            if state.startswith(b'Z') or int(number) <= 1 or int(number) == os.getpid():
                continue
            pid = int(number)
            try:
                # Verificar al miembro vivo, incluso si ya murió su lanzador.
                # Nunca se aceptan PID o grupos enviados por el comando.
                owner = os.getsid(pid)
            except (ProcessLookupError, PermissionError):
                continue
            if owner == session:
                try:
                    os.kill(pid, signal.SIGKILL)
                    active = True
                except ProcessLookupError:
                    pass
        if not active:
            return
        if time.monotonic() >= deadline:
            raise ValueError('quedan auxiliares activos en la sesión de pruebas')
        time.sleep(0.02)


def supervise(command, adapter=False, hook=None):
    # El supervisor exterior sigue midiendo los recursos del proyecto.
    monitor = hook or (None if adapter else Monitor(command))
    if monitor:
        monitor.sample()
    interrupted = None

    def interrupt(signum, frame):
        # No interrumpir el arranque ni abandonar la limpieza por otra señal.
        nonlocal interrupted
        interrupted = signum

    signal.signal(signal.SIGCHLD, signal.SIG_DFL)
    for sig in (signal.SIGINT, signal.SIGTERM, signal.SIGHUP):
        signal.signal(sig, interrupt)
    # El adaptador puede estar dentro de una tubería de init.sh. El líder
    # no terminará mientras un huérfano mantenga abierta la salida.
    reader, writer = os.pipe()
    with os.fdopen(reader, 'rb', buffering=0) as failures:
        try:
            os.set_blocking(reader, False)
            if hook:
                child = subprocess.Popen(command, start_new_session=True)
            else:
                env = dict(os.environ, HARNESS_SUPERVISED='1', HARNESS_FAILURE_FD=str(writer))
                child = subprocess.Popen(command, env=env, start_new_session=True, pass_fds=(writer,))
        finally:
            os.close(writer)
        return watch(child, monitor, failures, lambda: interrupted)


def adapter_message(failures):
    message = failures.read(2)
    if not message:
        return None
    if len(message) != 2 or message[:1] not in (b'C', b'P', b'I', b'R', b'V', b'D', b'S') or not message[1]:
        raise ValueError('aviso del adaptador inválido')
    kind, code = message[:1], message[1]
    if kind in (b'C', b'P'):
        name = 'cargo' if kind == b'C' else 'pnpm'
        print(f'{name} falló (exit {code}). Informe descartado.', file=sys.stderr, flush=True)
    return kind, code


def watch(child, monitor, failures, interruption):
    complete = False
    failure = None
    deadline = None
    # Cada --adapter posee una sesión privada. También puede recibir
    # etapas directamente un supervisor de recursos mediante el aviso S.
    hook = isinstance(monitor, HookMonitor)
    stages = monitor is None or hook

    def receive():
        nonlocal failure, deadline, stages
        if failure:
            return
        message = adapter_message(failures)
        while message and message[0] == b'S':
            stages = True
            message = adapter_message(failures)
        if not message:
            return
        kind, failure = message
        if kind == b'D' and monitor:
            # El grupo interior se cancela por separado. Esperar el EOF,
            # el reemplazo atómico del registro y el resumen de init.sh.
            deadline = time.monotonic() + 3
        elif not monitor and 'HARNESS_FAILURE_FD' in os.environ:
            os.write(int(os.environ['HARNESS_FAILURE_FD']), b'D' + bytes([failure]))

    try:
        interval = 0.2 if hook else 1
        sample_at = time.monotonic() + interval
        can_peek = hasattr(os, 'waitid') and hasattr(os, 'WNOWAIT')
        leader_done = False
        while True:
            receive()
            if interruption():
                return 128 + interruption()
            if failure and not deadline:
                break
            if deadline and time.monotonic() >= deadline:
                print('Registro incompleto: venció la espera del diagnóstico.', file=sys.stderr, flush=True)
                break
            # WNOWAIT evita recoger al líder. Sin waitid, ps también
            # distingue su salida de la de los demás miembros del grupo.
            if can_peek and not leader_done:
                info = os.waitid(os.P_PID, child.pid, os.WEXITED | os.WNOHANG | os.WNOWAIT)
                alive = not (info and info.si_pid)
                active = alive or group_state(child.pid)[0]
            else:
                active, alive = group_state(child.pid)
            if not active:
                receive()
                complete = True
                break
            if (not monitor or hook) and not alive:
                # Los adaptadores y hooks son finitos. El líder ya publicó
                # el informe y terminó. Su PID sigue reservado hasta wait().
                receive()
                if not failure:
                    time.sleep(ADAPTER_EXIT_GRACE)
                break
            if not alive and not leader_done:
                leader_done = True
                sample_at = 0
            if monitor and time.monotonic() >= sample_at:
                monitor.sample()
                sample_at = time.monotonic() + interval
            time.sleep(0.05 if not leader_done else 0.1)
    except RESOURCE_ERRORS as exc:
        receive()
        print('Pausa por recursos:', exc, file=sys.stderr, flush=True)
        if deadline:
            print('Registro incompleto: interrupción por recursos.', file=sys.stderr, flush=True)
        return failure or 75
    finally:
        # Hasta wait() el líder reserva su identificador. El grupo interior
        # debe terminar antes de que venza la gracia del exterior.
        try:
            if not complete:
                stop_group(child.pid, 0.1 if failure or not monitor else 0.4)
                receive()
            if stages:
                retire_stages(child.pid)
        finally:
            code = child.wait()
    if monitor:
        try:
            monitor.sample()
        except RESOURCE_ERRORS as exc:
            print('Pausa por recursos:', exc, file=sys.stderr, flush=True)
            return failure or 75
    return failure or (code if code >= 0 else 128 - code)


if __name__ == '__main__':
    try:
        if sys.argv[1:] == ['forecast']:
            print(forecast())
        elif sys.argv[1:2] == ['forecast'] and len(sys.argv) == 3:
            print(forecast(sys.argv[2], amount('HARNESS_FORECAST_FLOOR')))
        elif sys.argv[1:2] == ['--adapter']:
            sys.exit(supervise(sys.argv[2:], adapter=True))
        elif sys.argv[1:2] == ['--hook']:
            guard = HookMonitor(sys.argv[2])
            if len(sys.argv) == 3:
                guard.sample()
            else:
                sys.exit(supervise(sys.argv[3:], hook=guard))
        else:
            sys.exit(supervise(sys.argv[1:]))
    except RESOURCE_ERRORS as exc:
        print('Pausa por recursos:', exc, file=sys.stderr)
        sys.exit(75)
