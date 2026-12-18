"""Supervisa solo el grupo de procesos que lanza, sin retirar archivos."""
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
sys.path.insert(0, str(Path(__file__).resolve().parent))
from artifacts import inspect_run, owned

MIB = 1024 * 1024
RESOURCE_ERRORS = (ValueError, OSError, KeyError, subprocess.SubprocessError)


def amount(name):
    value = os.environ.get(name, '0')
    if not re.fullmatch(r'0|[1-9][0-9]{0,8}', value):
        raise ValueError(name)
    return int(value)


def allocated(path):
    output = subprocess.check_output(['du', '-skx', str(path)], timeout=30)
    return int(output.split()[0]) * 1024


def peak(directory):
    path = directory / 'peak-mib'
    if not os.path.lexists(path):
        return 0
    if owned(path).st_size > 12:
        raise ValueError('pico de disco inválido')
    number = int(path.read_text())
    if not 0 <= number < 10**9:
        raise ValueError('pico de disco inválido')
    return number


def forecast():
    recent = []
    for directory in Path.cwd().joinpath('.agent-team/runs').glob('run.*'):
        if (directory / 'closed').is_dir() and (directory / 'peak-mib').exists():
            inspect_run(directory)
            recent.append((owned(directory / 'closed', True).st_mtime, peak(directory)))
    # Máximo reciente con un 25 % adicional, redondeado hacia arriba.
    return (max((n for _, n in sorted(recent)[-20:]), default=0) * 5 + 3) // 4


class Monitor:
    def __init__(self):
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
            current = (tree + out + MIB - 1) // MIB
            if current > peak(self.run):
                with tempfile.NamedTemporaryFile(dir=self.run, mode='w', delete=False) as tmp:
                    tmp.write(str(current))
                os.replace(tmp.name, self.run / 'peak-mib')
        if self.tree and tree > self.tree * MIB:
            raise ValueError('se superó TEAM_WORKTREE_LIMIT_MIB')
        if self.output and out > self.output * MIB:
            raise ValueError('se superó TEAM_OUTPUT_LIMIT_MIB')


def interrupt(signum, frame):
    raise SystemExit(128 + signum)


def supervise(command):
    monitor = Monitor()
    monitor.sample()
    for sig in (signal.SIGINT, signal.SIGTERM, signal.SIGHUP):
        signal.signal(sig, interrupt)
    env = dict(os.environ, HARNESS_SUPERVISED='1')
    child = subprocess.Popen(command, env=env, start_new_session=True)
    try:
        while True:
            try:
                code = child.wait(timeout=1)
            except subprocess.TimeoutExpired:
                monitor.sample()
                continue
            monitor.sample()
            break
        return code if code >= 0 else 128 - code
    except RESOURCE_ERRORS as exc:
        # Conservar la causa original aunque falle la señal al grupo de procesos.
        print('Pausa por recursos:', exc, file=sys.stderr, flush=True)
        return 75
    finally:
        if child.returncode is None:
            # El PID del hijo sigue reservado hasta wait(). Solo su grupo.
            for sig in (signal.SIGTERM, signal.SIGKILL):
                try:
                    os.killpg(child.pid, sig)
                except ProcessLookupError:
                    break
                if sig == signal.SIGTERM:
                    time.sleep(0.4)
            child.wait()


if __name__ == '__main__':
    try:
        if sys.argv[1:] == ['forecast']:
            print(forecast())
        else:
            sys.exit(supervise(sys.argv[1:]))
    except RESOURCE_ERRORS as exc:
        print('Pausa por recursos:', exc, file=sys.stderr)
        sys.exit(75)
