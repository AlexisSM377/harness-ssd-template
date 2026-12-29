import sys
sys.path.insert(0, sys.argv[1])
import subprocess


def cli(*args):
    return subprocess.run([sys.executable, 'cli.py', *args], cwd=sys.argv[1], capture_output=True, text=True)


assert cli('listar', '--orden', 'prioridad').stdout.split() == ['Pagar', 'Llamar', 'Leer', 'Regar']
assert cli('listar').stdout.split() == ['Regar', 'Pagar', 'Leer', 'Llamar']
assert cli('listar', '--orden', 'nada').returncode != 0
