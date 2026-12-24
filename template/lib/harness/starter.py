"""Qué comandos usa este proyecto, según sus manifiestos. No ejecuta ni escribe nada.

Escribe una línea por opción de init.config.sh, OPCIÓN<TAB>valor, y NOTA<TAB>texto
con lo que conviene saber. scripts/harness las prueba antes de guardarlas.
"""
import json
import os
from pathlib import Path
import re
import shlex
import shutil
import sys

sys.dont_write_bytecode = True
# Las mismas carpetas que reconoce scripts/test-impact.
FRONTEND = ('frontend', 'web', 'apps/frontend', 'apps/web')
BACKEND = ('backend', 'api', 'apps/backend', 'apps/api')
READER = 'lib/harness/reports.py'
STEPS = ('install', 'build', 'lint', 'typecheck')


class Part:
    """Una carpeta con su propio manifiesto."""

    def __init__(self, folder):
        self.folder = Path(folder)
        self.commands = {}
        self.tools = []
        self.notes = []
        self.test = ''        # Orden que deja su informe en $HARNESS_TEST_REPORT
        self.format = 'junit'

    def has(self, *names):
        return any((self.folder/name).exists() for name in names)

    def text(self, name):
        try:
            return (self.folder/name).read_text(encoding='utf8')
        except (OSError, UnicodeDecodeError):
            return ''

    def up(self, name):
        """Ruta de un archivo del harness vista desde esta carpeta."""
        return os.path.relpath(name, self.folder)

    def inside(self, command):
        """La misma orden, escrita para ejecutarse desde la raíz."""
        return command if str(self.folder) == '.' else f'(cd {shlex.quote(str(self.folder))} && {command})'

    def convert(self, command, kind, extension):
        """Órdenes cuyo informe no es JUnit: se traduce para poder unirlo a otros."""
        return (f'{command} && python3 -I {self.up(READER)} {kind} "$HARNESS_TEST_REPORT.{extension}"'
                f' && rm -f "$HARNESS_TEST_REPORT.{extension}"')


def node(part, joined):
    package = json.loads(part.text('package.json') or '{}')
    scripts = package.get('scripts') or {}
    needs = {**(package.get('dependencies') or {}), **(package.get('devDependencies') or {})}
    # En un monorepo el archivo de bloqueo está en la raíz.
    places = (part, Part('.'))
    manager = next((name for place in places for name, lock in (
        ('pnpm', 'pnpm-lock.yaml'), ('yarn', 'yarn.lock'), ('bun', 'bun.lock'), ('bun', 'bun.lockb'),
        ('npm', 'package-lock.json')) if place.has(lock)), '')
    locked = bool(manager)
    manager = manager or 'pnpm'
    execute = {'pnpm': 'pnpm exec', 'yarn': 'yarn', 'bun': 'bunx --no-install', 'npm': 'npx --no-install'}[manager]
    if needs:
        if not locked:
            part.commands['install'] = f'{manager} install'
        elif manager == 'npm':
            part.commands['install'] = 'npm ci'
        elif manager == 'yarn' and part.has('.yarnrc.yml'):
            part.commands['install'] = 'yarn install --immutable'
        else:
            part.commands['install'] = f'{manager} install --frozen-lockfile'
    if 'build' in scripts:
        part.commands['build'] = f'{manager} run build'
    if 'lint' in scripts:
        part.commands['lint'] = f'{manager} run lint'
    named = next((name for name in ('typecheck', 'type-check', 'check-types') if name in scripts), '')
    if named:
        part.commands['typecheck'] = f'{manager} run {named}'
    elif 'typescript' in needs and part.has('tsconfig.json'):
        part.commands['typecheck'] = f'{execute} tsc --noEmit'

    script = scripts.get('test', '')
    native = re.fullmatch(r'(?:node|(tsx))((?:\s+[^&|;<>]*?)?)\s--test\b([^&|;<>]*)', script.strip())
    if 'vitest' in needs:
        part.test = f'{execute} vitest run --reporter=junit --outputFile="$HARNESS_TEST_REPORT"'
    elif 'jest' in needs:
        if joined:
            part.test = part.convert(f'{execute} jest --ci --json --outputFile="$HARNESS_TEST_REPORT.json"',
                                     'jest-junit', 'json')
        else:
            part.format = 'jest'
            part.test = f'{execute} jest --ci --json --outputFile="$HARNESS_TEST_REPORT"'
    elif native:
        flags = ('--import tsx ' if native[1] else '')+f'{native[2].strip()} {native[3].strip()}'.strip()
        part.test = f'bash {part.up("scripts/test-node")} {flags}'.strip()
    elif script and 'no test specified' not in script:
        part.notes.append(f'`{script}` no se reconoce. Configura TEST_CMD a mano (docs/verification.md)')
    # El gestor solo se exige si alguna orden lo usa.
    used = ' '.join([*part.commands.values(), part.test]).split()
    part.tools += ['node'] + ([manager] if manager in used or execute.split()[0] in used else [])


def python(part, joined):
    manifest = part.text('pyproject.toml')
    listed = manifest+''.join(part.text(path.name) for path in part.folder.glob('requirements*.txt'))
    if part.has('uv.lock'):
        run, part.commands['install'] = 'uv run', 'uv sync --locked'
        part.tools.append('uv')
    elif part.has('poetry.lock'):
        run, part.commands['install'] = 'poetry run', 'poetry install --no-interaction'
        part.tools.append('poetry')
    elif part.has('requirements.txt', 'requirements-dev.txt'):
        run = '.venv/bin/python -m'
        wanted = [name for name in ('requirements.txt', 'requirements-dev.txt') if part.has(name)]
        files = ' '.join(f'-r {name}' for name in wanted)
        # uv crea el entorno aunque el sistema no traiga python3-venv (Debian y Ubuntu)
        tool, create, install = (
            ('uv', 'uv venv -q .venv', 'uv pip install -q -p .venv') if shutil.which('uv') else
            ('python3', 'python3 -m venv .venv', '.venv/bin/python -m pip install -q'))
        part.commands['install'] = f'{{ [ -x .venv/bin/python ] || {create}; }} && {install} {files}'
        part.tools.append(tool)
    else:
        run = '.venv/bin/python -m' if part.has('.venv/bin/python') else 'python3 -m'
        part.tools.append('python3')
    if re.search(r'\bruff\b', listed) or part.has('ruff.toml', '.ruff.toml'):
        part.commands['lint'] = f'{run} ruff check .'
    if re.search(r'\bmypy\b', listed) or part.has('mypy.ini'):
        part.commands['typecheck'] = f'{run} mypy .'
    tests = [path for place in ('tests', 'test', '.') for path in (part.folder/place).glob('test*.py')]
    if re.search(r'\bpytest\b', listed) or part.has('pytest.ini', 'conftest.py', 'tests/conftest.py'):
        part.test = f'{run} pytest -q --junitxml="$HARNESS_TEST_REPORT"'
    elif any('unittest' in path.read_text(encoding='utf8', errors='replace') for path in tests):
        place = next(path.parent.relative_to(part.folder).as_posix() for path in tests)
        interpreter = {'uv run': 'uv run python', 'poetry run': 'poetry run python'}.get(run, run[:-3])
        if joined:
            part.notes.append('unittest no se puede unir a otras pruebas: usa pytest o configura TEST_CMD a mano')
        else:
            part.format = 'tap'
            part.test = (f'{interpreter} -I -B {part.up("lib/harness/unittest_tap.py")} --project-root'
                         f' discover -s {place}')


def go(part, joined):
    part.tools.append('go')
    part.commands['build'] = 'go build ./...'
    linter = part.has('.golangci.yml', '.golangci.yaml', '.golangci.toml')
    part.commands['lint'] = 'golangci-lint run' if linter else 'go vet ./...'
    if joined:
        part.test = part.convert('go test -json ./... >"$HARNESS_TEST_REPORT.json"', 'go-junit', 'json')
    else:
        part.format = 'go-json'
        part.test = 'go test -json ./... >"$HARNESS_TEST_REPORT"'


def rust(part, joined):
    part.tools.append('cargo')
    locked = ' --locked' if part.has('Cargo.lock') else ''
    part.commands['build'] = f'cargo build{locked}'
    part.test = part.convert(f'set -o pipefail && cargo test{locked} | tee "$HARNESS_TEST_REPORT.txt"', 'cargo-junit', 'txt')


def php(part, joined):
    listed = part.text('composer.json')
    part.tools += ['php', 'composer']
    part.commands['install'] = 'composer install --no-interaction --quiet'
    if 'phpstan' in listed or 'larastan' in listed:
        part.commands['typecheck'] = 'vendor/bin/phpstan analyse --no-progress'
    if 'laravel/pint' in listed:
        part.commands['lint'] = 'vendor/bin/pint --test'
    runner = 'pest' if 'pestphp/pest' in listed else 'phpunit' if 'phpunit/phpunit' in listed else ''
    if runner:
        part.test = f'vendor/bin/{runner} --log-junit "$HARNESS_TEST_REPORT"'


def dotnet(part, joined):
    part.tools.append('dotnet')
    part.commands['build'] = 'dotnet build --nologo'
    if joined:
        part.notes.append('.NET no se puede unir a otras pruebas: configura TEST_CMD a mano (docs/verification.md)')
    else:
        part.format = 'trx'
        part.test = ('dotnet test --nologo --logger "trx;LogFileName=results.trx" --results-directory '
                     '"$HARNESS_TEST_REPORT.d" && cp "$HARNESS_TEST_REPORT.d/results.trx" "$HARNESS_TEST_REPORT"')


def inspect(folder, joined=False):
    part = Part(folder)
    for names, reader in ((('package.json',), node), (('go.mod',), go), (('Cargo.toml',), rust),
                          (('composer.json',), php),
                          (('pyproject.toml', 'requirements.txt', 'requirements-dev.txt'), python)):
        # Laravel y Django traen un package.json para sus estilos: manda quien tiene pruebas.
        if part.has(*names) and part.test:
            part.notes.append(f'También hay {names[0]}: revisa si necesita sus propias órdenes')
        elif part.has(*names):
            before = dict(part.commands)
            reader(part, joined)
            part.commands = {step: ' && '.join(filter(None, dict.fromkeys(
                (before.get(step), part.commands.get(step))))) for step in {**before, **part.commands}}
    if not part.test and (list(part.folder.glob('*.sln')) or list(part.folder.glob('*.csproj'))):
        dotnet(part, joined)
    if not part.test and part.has('pom.xml', 'build.gradle', 'build.gradle.kts'):
        part.notes.append('Java y Kotlin dejan un informe por clase: configura los comandos a mano (docs/verification.md)')
    return part


def propose():
    root = inspect('.')
    sides = [next((inspect(name, True) for name in names if Path(name).is_dir()
                   and (inspect(name).test or inspect(name).commands)), None) for names in (FRONTEND, BACKEND)]
    sides = [side for side in sides if side]
    parts = [root] if root.test or not sides else ([root] if root.commands else [])+sides
    out, notes = {}, [note for part in parts for note in part.notes]
    tools = list(dict.fromkeys(tool for part in parts for tool in part.tools))
    if tools:
        out['REQUIRED_TOOLS'] = ' '.join(tools)
    for step in STEPS:
        # Una orden de la raíz suele cubrir las carpetas: no se repite en cada una.
        chosen = [root] if root.commands.get(step) else parts
        commands = [part.inside(part.commands[step]) for part in chosen if part.commands.get(step)]
        if commands:
            out[f'{step.upper()}_CMD'] = ' && '.join(commands)
    tested = [part for part in parts if part.test]
    if len(tested) == 1:
        out['TEST_REPORT_FORMAT'] = tested[0].format
        out['TEST_CMD'] = tested[0].inside(tested[0].test)
    elif tested:
        names = [f'$HARNESS_TEST_REPORT.{number}' for number, _ in enumerate(tested, 1)]
        steps = [f'(export HARNESS_TEST_REPORT="{name}"; {part.inside(part.test)})'
                 for name, part in zip(names, tested)]
        files = ' '.join(f'"{name}"' for name in names)
        out['TEST_REPORT_FORMAT'] = 'junit'
        out['TEST_CMD'] = ' && '.join(
            [*steps, f'python3 -I {READER} merge-junit {files}', f'rm -f {files}'])
        # Mientras se desarrolla solo se prueba la parte que cambió.
        for area, side in (('FRONTEND', FRONTEND), ('BACKEND', BACKEND)):
            match = next((part for part in tested if part.folder.as_posix() in side), None)
            if match:
                out[f'{area}_DIRS'] = match.folder.as_posix()
                out[f'{area}_TEST_CMD'] = match.inside(match.test)
                out[f'{area}_TEST_FORMAT'] = match.format
    if not tested and parts and any(part.tools for part in parts):
        notes.append('No encontré pruebas. Cuando existan, repite harness setup')
    return out, notes


if __name__ == '__main__':
    try:
        options, notes = propose()
    except (OSError, ValueError, TypeError, AttributeError) as error:
        sys.exit(f'No se pudo leer un manifiesto del proyecto: {error}')
    for name, value in options.items():
        print(name, value, sep='\t')
    for note in dict.fromkeys(notes):
        print('NOTA', note, sep='\t')
