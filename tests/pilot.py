"""Piloto local opcional de migración y disco sobre una copia de Harness."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import time

ROOT = Path(__file__).resolve().parents[1]
BASE = 'fa9b2d0b69b066ff1f40e2fcd95e6df6f270f103'
SUITES = ('agent-team', 'apply-template')


def run(*args, cwd=ROOT, **kwargs):
    try:
        return subprocess.check_output(args, cwd=cwd, text=True, **kwargs)
    except subprocess.CalledProcessError as exc:
        if exc.output:
            print(exc.output[-1500:], flush=True)
        raise


def export_tree(ref, destination):
    destination.mkdir()
    archive = destination.parent / 'source.tar'
    run('git', 'archive', '--format=tar', '-o', archive, ref)
    run('tar', 'xf', archive, cwd=destination)
    archive.unlink()


def size_kib(directory):
    output = subprocess.check_output(['du', '-skx', directory], stderr=subprocess.PIPE,
                                     env=dict(os.environ, LC_ALL='C'))
    return int(output.split()[0])


def concurrent_checks(source, tmp):
    jobs = {}
    samples = []
    discarded = 0
    start = time.monotonic()
    try:
        for suite in SUITES:
            work = tmp / suite
            work.mkdir()
            # Los casos que empiezan sin Git deben estar aislados también
            # cuando TMPDIR se encuentra dentro de otro repositorio.
            env = dict(os.environ, TMPDIR=str(work), GIT_CEILING_DIRECTORIES=str(tmp),
                       HARNESS_JSON_RUNTIME='python3')
            with (work / 'run.log').open('w') as log:
                jobs[suite] = subprocess.Popen(
                    ['bash', f'tests/{suite}-test.sh'], cwd=source,
                    stdout=log, stderr=subprocess.STDOUT, env=env)
        while True:
            sizes = []
            for suite in SUITES:
                try:
                    sizes.append(size_kib(tmp / suite))
                except subprocess.CalledProcessError as exc:
                    # Un archivo temporal puede desaparecer durante du.
                    if not exc.stderr or any(b'No such file or directory' not in line
                                             for line in exc.stderr.splitlines()):
                        raise RuntimeError(exc.stderr.decode(errors='replace')) from exc
                    discarded += 1
                    break
            if len(sizes) == len(jobs):
                samples.append((sizes, shutil.disk_usage(tmp).free // 1024))
            if all(job.poll() is not None for job in jobs.values()):
                break
            time.sleep(0.5)
        for suite, job in jobs.items():
            output = (tmp / suite / 'run.log').read_text()
            if job.returncode or 'PASS:' not in output:
                raise RuntimeError(f'{suite}: {output[-1500:]}')
    finally:
        for job in jobs.values():
            if job.poll() is None:
                job.terminate()
            job.wait()
    if not samples:
        raise RuntimeError('No hay muestras completas de disco')
    return dict(seconds=round(time.monotonic() - start, 2), samples=len(samples),
                discarded=discarded, device=tmp.stat().st_dev,
                peak_kib={s: max(row[i] for row, _ in samples) for i, s in enumerate(SUITES)},
                simultaneous_peak_kib=max(sum(row) for row, _ in samples),
                min_free_kib=min(free for _, free in samples))


def pilot(tmp):
    head = run('git', 'rev-parse', 'HEAD').strip()
    old, app = tmp / 'base', tmp / 'project'
    export_tree(BASE, old)
    app.mkdir()
    source = app / 'src'
    export_tree(head, source)
    run('bash', old / 'apply-template.sh', app, 'Harness', 'Bash')
    # Aserciones sobre los dos motores de consulta del proyecto instalado.
    (app / 'pilot.test.cjs').write_text("""
const {test} = require('node:test')
const assert = require('node:assert/strict')
const {execFileSync} = require('node:child_process')
const {readFileSync} = require('node:fs')
for (const runtime of ['node', 'python3']) {
  test('count all con ' + runtime, () => {
    const result = execFileSync('bash', ['scripts/feature-list-query','count','all'],
      { encoding:'utf8', env:{...process.env, HARNESS_JSON_RUNTIME:runtime} })
    assert.equal(result.trim(), String(JSON.parse(readFileSync('feature_list.json')).length))
  })
}
""")
    config = app / 'init.config.sh'
    with config.open('a') as stream:
        stream.write("""
HARNESS_PROFILE=lite
export REQUIRED_CHECKS="test"
TEST_CMD='set -o pipefail; node --test --test-reporter=tap pilot.test.cjs | tee "$HARNESS_TEST_REPORT"'
""")
    before = config.read_bytes()
    run('git', 'init', '-q', cwd=app)
    run('git', 'add', '-A', cwd=app)
    run('git', '-c', 'user.name=Pilot', '-c', 'user.email=pilot@localhost',
        '-c', 'commit.gpgsign=false', 'commit', '-qm', 'base', cwd=app)
    verify = 'bash scripts/harness check --fresh'
    run(*verify.split(), cwd=app)
    upgrade = ['bash', source / 'apply-template.sh', '--upgrade', app]
    run(*upgrade, '--dry-run')
    if run('git', 'status', '--porcelain', cwd=app):
        raise RuntimeError('La simulación modificó el proyecto')
    env = dict(os.environ, HARNESS_UPGRADE_VERIFY=verify)
    result = run(*upgrade, env=env)
    again = run(*upgrade)
    # El instalador puede añadir opciones comentadas sin cambiar la política.
    after = config.read_bytes()
    appended = after[len(before):].splitlines()
    if (not after.startswith(before) or
            any(line.strip() and not line.lstrip().startswith(b'#') for line in appended) or '0 en conflicto' not in result or
            'Resumen: 0 nuevos, 0 actualizados, 0 fusionados, 0 en conflicto' not in again):
        raise RuntimeError('Revisar la configuración o la actualización repetida')
    print(json.dumps(dict(base=BASE, candidate=head, migration='ok',
                          update=next(s for s in result.splitlines() if s.startswith('Resumen:')),
                          project_kib=size_kib(app))), flush=True)
    print(json.dumps(concurrent_checks(source, tmp)), flush=True)


if __name__ == '__main__':
    # Un TMPDIR explícito fija el volumen a medir. No cambiarlo en silencio.
    with tempfile.TemporaryDirectory(prefix='harness-pilot-', dir=os.environ.get('TMPDIR')) as directory:
        pilot(Path(directory).resolve())
