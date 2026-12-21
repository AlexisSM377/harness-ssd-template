"""Salidas desechables registradas al crearlas. El borrado requiere Linux."""
import argparse
import contextlib
import fcntl
import hashlib
import json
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

RUN = re.compile(r'run\.[a-zA-Z0-9]+')
LABEL = re.compile(r'[a-zA-Z0-9][a-zA-Z0-9_.-]{0,99}')


def require(condition, reason):
    if not condition:
        raise ValueError(reason)


def owned(path, directory=False):
    info = path.lstat()
    require(info.st_uid == os.getuid(), 'otro propietario')
    if directory:
        require(stat.S_ISDIR(info.st_mode), 'directorio sustituido o enlazado')
    else:
        require(stat.S_ISREG(info.st_mode) and info.st_nlink == 1, 'archivo especial o enlazado')
    return info


def identity(info):
    return f'{info.st_uid}:{info.st_dev}:{info.st_ino}'


def inspect_run(directory):
    require(RUN.fullmatch(directory.name), 'id de ejecución inválido')
    work = directory.parent.parent
    require(directory.parent.name == 'runs' and work.name == '.agent-team', 'raíz inválida')
    require(directory.resolve(strict=True) == directory, 'ruta no canónica')
    for path in (work, directory.parent, directory):
        owned(path, True)
    meta = directory / 'metadata'
    owned(meta)
    feature, path, stamp, _ = meta.read_text().splitlines()
    require(re.fullmatch(r'[a-zA-Z0-9][a-zA-Z0-9._-]*', feature), 'tarea inválida')
    output = directory / 'output'
    require(str(output) == path and stamp == identity(owned(output, True)), 'identidad alterada')
    return work, feature, output


def signature(file):
    info = os.fstat(file.fileno())
    require(stat.S_ISREG(info.st_mode) and info.st_nlink == 1, 'archivo no exclusivo')
    digest = hashlib.sha256()
    for chunk in iter(lambda: file.read(1024 * 1024), b''):
        digest.update(chunk)
    return [identity(info), info.st_ctime_ns, info.st_size, digest.hexdigest()]


def active_output(label):
    require(LABEL.fullmatch(label), 'etiqueta inválida')
    output = Path(os.environ.get('HARNESS_RUN_DIR', ''))
    directory = output.parent
    work, feature, expected = inspect_run(directory)
    require(output == expected and not (directory / 'closed').exists(), 'ejecución cerrada')
    state = work / 'state' / feature
    owned(state)
    require('run=' + directory.name in state.read_text().splitlines(), 'ejecución inactiva')
    return directory, output


def build_dir(label):
    """Inventario de directorios por adaptador, sin autorizar su borrado."""
    directory, output = active_output(label)
    adapters = directory / 'adapters'
    adapters.mkdir(mode=0o700, exist_ok=True)
    owned(adapters, True)
    path, record = output / label, adapters / label
    if os.path.lexists(record):
        owned(record)
        require(identity(owned(path, True)) == record.read_text().rstrip(),
                'cambió el directorio del adaptador')
    else:
        # mkdir exclusivo. Ni siquiera se adopta un directorio vacío.
        path.mkdir(mode=0o700)
        with record.open('x') as stream:
            print(identity(owned(path, True)), file=stream)
    print(path)


def store(label):
    directory, output = active_output(label)
    records = directory / 'records'
    records.mkdir(mode=0o700, exist_ok=True)
    owned(records, True)
    # Nunca se adopta una ruta existente. Un corte deja un archivo sin
    # registrar, por lo que la limpieza conserva la ejecución completa.
    with tempfile.NamedTemporaryFile(dir=output, prefix=label + '.', delete=False) as file:
        shutil.copyfileobj(sys.stdin.buffer, file)
        file.flush()
        file.seek(0)
        result = signature(file)
    path = Path(file.name)
    with (records / path.name).open('x') as record:
        json.dump(result, record)
    print(path)


def closed_run(directory, cutoff):
    work, feature, output = inspect_run(directory)
    for name in ('state', 'cleanup'):
        require(not os.path.lexists(work / name / feature), 'tarea activa o retenida')
    require(not os.path.lexists(work / ('launch-' + feature)), 'arranque pendiente')
    require((directory / 'closed').is_dir(), 'sin cierre confirmado')
    closed = owned(directory / 'closed', True)
    require(max(closed.st_mtime, closed.st_ctime) <= cutoff, 'cierre reciente')
    return output


def allocated(path):
    """Bytes asignados bajo una carpeta, sin seguir enlaces."""
    def stop(error):
        raise error
    total = path.lstat().st_blocks * 512
    for root, dirs, files in os.walk(path, onerror=stop):
        for name in dirs + files:
            total += os.lstat(os.path.join(root, name)).st_blocks * 512
    return total


def build_dirs(directory, output):
    """Carpetas registradas por --build-dir. Se conservan para revisión manual,
    pero no impiden retirar los archivos registrados por --store."""
    adapters = directory / 'adapters'
    if not os.path.lexists(adapters):
        return {}
    owned(adapters, True)
    found = {}
    for label in sorted(os.listdir(adapters)):
        require(LABEL.fullmatch(label), 'registro de adaptador inválido')
        record = adapters / label
        owned(record)
        path = output / label
        if not os.path.lexists(path):
            continue
        require(identity(owned(path, True)) == record.read_text().rstrip(),
                'cambió el directorio del adaptador ' + label)
        found[label] = allocated(path)
    return found


def review(directory, args):
    cutoff = time.time() - args.older_hours * 3600
    output = closed_run(directory, cutoff)
    builds = build_dirs(directory, output)
    records = directory / 'records'
    names = set(os.listdir(output)) - set(builds)
    if not names:
        return 'sin salidas desechables', 0, builds
    require(records.is_dir(), 'salidas sin registrar')
    owned(records, True)
    stored = set(os.listdir(records))
    require(not stored & set(builds), 'registro duplicado')
    require(names == stored, 'archivos ajenos o inventario incompleto')
    require(sys.platform == 'linux' and hasattr(fcntl, 'F_SETLEASE') and shutil.which('lsof'),
            'se necesitan Linux, leases y lsof para comprobar actividad')
    active = subprocess.run(['lsof', '-nP', '-w', '+D', output], capture_output=True, timeout=20)
    require(active.returncode == 1 and not active.stdout and not active.stderr, 'actividad o comprobación incierta')
    with contextlib.ExitStack() as stack:
        fd = os.open(output, os.O_DIRECTORY | os.O_NOFOLLOW)
        stack.callback(os.close, fd)
        require(identity(os.fstat(fd)) == identity(owned(output, True)), 'directorio sustituido')
        verified = {}
        size = 0
        for name in sorted(names):
            info = owned(output / name)
            require(info.st_dev == os.fstat(fd).st_dev, 'otro volumen')
            record = records / name
            owned(record)
            raw = os.open(name, os.O_RDWR | os.O_NOFOLLOW | os.O_NONBLOCK, dir_fd=fd)
            file = stack.enter_context(os.fdopen(raw, 'r+b'))
            # Si otro proceso ya abrió el archivo, el kernel deniega el lease.
            fcntl.fcntl(file, fcntl.F_SETLEASE, fcntl.F_WRLCK)
            saved = json.loads(record.read_bytes())
            require(signature(file) == saved, 'salida modificada')
            verified[name] = (file, saved)
            size += info.st_blocks * 512
        require(size >= args.min_kib * 1024, 'por debajo del tamaño mínimo')
        if not args.apply:
            return 'candidata', size, builds
        closed_run(directory, cutoff)
        require(names == set(os.listdir(fd)) - set(builds), 'contenido cambiado')
        for name, (file, saved) in verified.items():
            current = os.stat(name, dir_fd=fd, follow_symlinks=False)
            require([identity(current), current.st_ctime_ns, current.st_size] == saved[:3]
                    and fcntl.fcntl(file, fcntl.F_GETLEASE) == fcntl.F_WRLCK, 'actividad concurrente')
            os.unlink(name, dir_fd=fd)
        return 'retirada', size, builds


def main():
    parser = argparse.ArgumentParser(allow_abbrev=False)
    target = parser.add_mutually_exclusive_group()
    target.add_argument('--store', metavar='ETIQUETA')
    target.add_argument('--build-dir', metavar='ADAPTADOR')
    parser.add_argument('--older-hours', type=int, default=168)
    parser.add_argument('--min-kib', type=int, default=0)
    parser.add_argument('--apply', action='store_true')
    args = parser.parse_args()
    if args.build_dir is not None:
        require(not args.apply, 'opciones incompatibles')
        build_dir(args.build_dir)
        return
    if args.store is not None:
        require(not args.apply, 'opciones incompatibles')
        store(args.store)
        return
    require(args.older_hours >= 0 and args.min_kib >= 0, 'límites negativos')
    base = Path.cwd() / '.agent-team' / 'runs'
    require(not base.is_symlink() and not base.parent.is_symlink(), 'raíz enlazada')
    if hasattr(signal, 'SIGIO'):
        signal.signal(signal.SIGIO, signal.SIG_IGN)
    total = kept = 0
    for directory in sorted(base.glob('run.*')):
        try:
            reason, size, builds = review(directory, args)
            total += size
            kept += sum(builds.values())
            line = f'{directory.name}: {reason}, {size} bytes'
            if builds:
                labels = ', '.join(f'{label} {n}' for label, n in builds.items())
                line += f' · compilación conservada: {sum(builds.values())} bytes ({labels})'
            print(line)
        except (ValueError, OSError, subprocess.TimeoutExpired, RuntimeError) as exc:
            print(f'{directory.name}: se conserva ({exc})')
    print(('Retirados' if args.apply else 'Candidatos') + f': {total} bytes asignados')
    if kept:
        print(f'Compilación conservada para revisión manual: {kept} bytes asignados')


if __name__ == '__main__':
    try:
        main()
    except (ValueError, OSError) as error:
        sys.exit(str(error))
