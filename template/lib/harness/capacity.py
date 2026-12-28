"""Capacidad visible para el proceso. La RAM desconocida se distingue de cero."""
import os
from pathlib import Path
import re
import subprocess
import sys

MIB = 1024 * 1024


def _read(path):
    try:
        return path.read_text(encoding='utf-8', errors='replace').strip()
    except OSError:
        return ''


def _linux(cpus, proc=Path('/proc'), root=Path('/sys/fs/cgroup')):
    match = re.search(r'^MemAvailable:\s*(\d+)\s+kB$', _read(proc / 'meminfo'), re.M)
    ram = int(match[1]) // 1024 if match else None
    if not (root / 'cgroup.controllers').is_file():
        return cpus, ram

    # Incluye la raíz visible aunque el namespace no deje ver el grupo del proceso.
    group = re.search(r'^0::/([^\n]*)$', _read(proc / 'self/cgroup'), re.M)
    relative = Path(group[1] if group else '.')
    directory = root if relative.is_absolute() or '..' in relative.parts else root / relative
    while True:
        quota = _read(directory / 'cpu.max').split()
        if len(quota) == 2 and all(n.isdecimal() for n in quota) and int(quota[1]):
            cpus = min(cpus, max(1, int(quota[0]) // int(quota[1])))
        limit = _read(directory / 'memory.max')
        if limit.isdecimal():
            used = _read(directory / 'memory.current')
            if used.isdecimal():
                remaining = max(0, int(limit) - int(used)) // MIB
                ram = min(ram, remaining) if ram is not None else remaining
        if directory == root:
            return cpus, ram
        directory = directory.parent


def _query(*args):
    try:
        return subprocess.check_output(args, stderr=subprocess.DEVNULL, timeout=2,
                                       text=True, errors='replace').strip()
    except (OSError, subprocess.SubprocessError):
        return ''


def _mac_ram():
    stats = _query('/usr/bin/vm_stat')
    size = re.search(r'page size of (\d+) bytes', stats)
    # Estimación conservadora. Las páginas especulativas ya cuentan como libres.
    pages = re.findall(r'^Pages (?:free|inactive):[ \t]*(\d+)\.?[ \t]*$', stats, re.M)
    if size and int(size[1]) and pages:
        return sum(map(int, pages)) * int(size[1]) // MIB
    return None


def capacity():
    """Devuelve (CPU efectivas, MiB disponibles o None) en cada admisión."""
    cpus = os.cpu_count()
    if not cpus and sys.platform == 'darwin':
        online = _query('/usr/sbin/sysctl', '-n', 'hw.activecpu')
        cpus = int(online) if online.isdecimal() else None
    try:
        affinity = len(os.sched_getaffinity(0))
        cpus = min(cpus, affinity) if cpus else affinity
    except (AttributeError, OSError):
        pass
    cpus = max(1, cpus or 1)
    if sys.platform.startswith('linux'):
        return _linux(cpus)
    return cpus, _mac_ram() if sys.platform == 'darwin' else None
