"""Comparación optativa de escenas HTML autónomas con Playwright del proyecto."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import signal
import subprocess
import sys
import tempfile


def local(path, suffixes):
    if (path.is_absolute() or '..' in path.parts or path.suffix.lower() not in suffixes
            or not path.is_file() or path.resolve() != Path.cwd()/path
            or any(part.startswith('.env') for part in path.parts)):
        sys.exit(f'Se necesita un archivo local regular sin enlaces: {path}')
    if path.stat().st_size > 16 * 1024 * 1024:
        sys.exit(f'La escena supera 16 MiB: {path}')
    return path.read_bytes()


def runner():
    node = shutil.which('node')
    if node:
        for package in ('@playwright/test', 'playwright'):
            root = Path.cwd()/'node_modules'/package
            entry = root if package.startswith('@') else root/'test'
            if (root/'cli.js').is_file() and (root/'package.json').is_file():
                return node, root/'cli.js', entry
    sys.exit('Verificación visual pendiente. Faltan Node y/o @playwright/test local. '
             'Usa la instalación del proyecto con Chromium disponible.')


TEST = r"""
const { test, expect } = require(PACKAGE);
const fs = require('node:fs');
test('escena local', async ({ page }) => {
  await page.context().route('**/*', route => route.abort());
  const csp = "default-src 'none'; style-src 'unsafe-inline'; img-src data:; font-src data:";
  await page.setContent('<meta http-equiv="Content-Security-Policy" content="' + csp + '">' +
      fs.readFileSync('scene.html', 'utf8'));
  await expect(page).toHaveScreenshot('scene.png', {animations: 'disabled', maxDiffPixels: 0});
});
"""


def run(options, work, name, source, expected, installed):
    node, cli, entry = installed
    # Configuración independiente. No hereda webServer, globalSetup ni autenticación.
    config = {
        'testDir': '.', 'testMatch': '**/visual.spec.cjs',
        'workers': 1, 'retries': 0, 'timeout': 15000, 'outputDir': './results',
        'reporter': [['json', {'outputFile': 'cases.json'}]],
        'updateSnapshots': 'missing' if options.candidate else 'none',
        'snapshotPathTemplate': '{testDir}/{arg}{ext}',
        'use': {'browserName': 'chromium', 'javaScriptEnabled': False,
                'serviceWorkers': 'block', 'timezoneId': 'UTC', 'locale': 'es-MX',
                'viewport': {'width': options.width, 'height': options.height}}
    }
    if options.chromium:
        config['use']['launchOptions'] = {'executablePath': str(Path(options.chromium).resolve(strict=True))}
    env = {key: os.environ[key] for key in ('HOME', 'PATH', 'LANG', 'PLAYWRIGHT_BROWSERS_PATH')
           if key in os.environ}
    with tempfile.TemporaryDirectory(prefix='runner-', dir=work) as tmp:
        folder = Path(tmp)
        (folder/'scene.html').write_bytes(source)
        shot = folder/'scene.png'
        if not options.candidate:
            shot.write_bytes(expected)
        (folder/'config.cjs').write_text('module.exports = '+json.dumps(config), encoding='utf8')
        (folder/'visual.spec.cjs').write_text(TEST.replace('PACKAGE', json.dumps(str(entry))), encoding='utf8')
        with (work/'runner.log').open('wb') as log:
            process = subprocess.Popen([node, cli, 'test', '--config=config.cjs'], cwd=folder,
                                       stdin=subprocess.DEVNULL, stdout=log, stderr=subprocess.STDOUT,
                                       env=env, start_new_session=True)
        try:
            code = process.wait(timeout=45)
        except (subprocess.TimeoutExpired, KeyboardInterrupt):
            try:
                os.killpg(process.pid, signal.SIGKILL)
            except ProcessLookupError:
                pass
            process.wait()
            sys.exit('Verificación visual interrumpida o agotó el plazo de 45 s.')
        if not (folder/'cases.json').is_file():
            sys.exit(f'Playwright no produjo el informe. Revisa {work/"runner.log"}.')
        report = json.loads((folder/'cases.json').read_text(encoding='utf8'))
        stats = report.get('stats', {})
        if (code or report.get('errors') or stats.get('expected') != 1 or
                any(stats.get(k) != 0 for k in ('unexpected', 'skipped', 'flaky'))):
            for kind in ('actual', 'diff'):
                for png in (folder/'results').rglob(f'*-{kind}.png'):
                    shutil.copyfile(png, work/f'{kind}.png')
            if not options.candidate and (work/'actual.png').is_file():
                return 'diferente'
            sys.exit(f'Escena sin verificar. Comprueba Chromium y Playwright en {work/"runner.log"}.')
        if options.candidate:
            image = shot.read_bytes()
            if not image.startswith(b'\x89PNG\r\n\x1a\n'):
                sys.exit('No se obtuvo una propuesta PNG válida.')
            (work/name).write_bytes(image)
            return 'propuesta'
        return 'coincide'


def main():
    parser = argparse.ArgumentParser(prog='harness visual')
    parser.add_argument('scene', metavar='ESCENA')
    parser.add_argument('html', type=Path, metavar='HTML')
    parser.add_argument('--width', type=int, default=1280)
    parser.add_argument('--height', type=int, default=720)
    parser.add_argument('--candidate', action='store_true', help='generar una propuesta separada')
    parser.add_argument('--chromium', metavar='RUTA', help='binario local de Chromium')
    args = parser.parse_args()
    if not re.fullmatch('[a-zA-Z0-9][a-zA-Z0-9_-]{0,63}', args.scene):
        parser.error('escena inválida, usa letras, dígitos, guion o guion bajo')
    if not (200 <= args.width <= 3840 and 200 <= args.height <= 3840):
        parser.error('dimensiones fuera del intervalo 200–3840')
    source = local(args.html, ('.html', '.htm'))
    name = f'{args.scene}-{args.width}x{args.height}.png'
    baseline = Path('tests/visual-baselines')/name
    if not args.candidate and not baseline.exists():
        sys.exit(f'Falta {baseline}. Genera una propuesta con --candidate y solicita revisión humana.')
    expected = None if args.candidate else local(baseline, ('.png',))
    installed = runner()
    work = Path(tempfile.mkdtemp(prefix='harness-visual-'))
    commit = subprocess.run(['git', 'rev-parse', '--verify', 'HEAD'], capture_output=True, text=True)
    meta = {'scene': name, 'commit': commit.stdout.strip() or None,
            'html_sha256': hashlib.sha256(source).hexdigest(),
            'baseline_sha256': hashlib.sha256(expected).hexdigest() if expected is not None else None,
            'status': 'pendiente'}
    report = work/'visual.json'
    report.write_text(json.dumps(meta, indent=2)+'\n', encoding='utf8')
    print(f'Informe local: {report}', flush=True)
    meta['status'] = run(args, work, name, source, expected, installed)
    report.write_text(json.dumps(meta, indent=2)+'\n', encoding='utf8')
    if meta['status'] == 'diferente':
        sys.exit(f'La escena difiere de la referencia. Revisa las imágenes en {work}')
    if args.candidate:
        print(f'Propuesta sin aprobar: {work/name}')
        print(f'Revisa la imagen antes de guardarla manualmente en {baseline}.')
    else:
        print(f'OK escena {args.scene} coincide con {baseline}')


if __name__ == '__main__':
    try:
        main()
    except (OSError, ValueError, TypeError, AttributeError) as exc:
        sys.exit(f'Verificación visual pendiente: {exc}')
