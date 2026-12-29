"""Causas de los rechazos: qué parte del harness falla más. Solo datos locales."""
from collections import Counter
from datetime import date
import hashlib
from pathlib import Path
import re
import sys

sys.dont_write_bytecode = True
LOG = Path('.agent-team/rejections.tsv')
# Cada causa apunta a la pieza que conviene mejorar.
CAUSES = {
    'spec': 'aclara los requisitos antes de aprobarlos (docs/specs.md)',
    'contexto': 'faltaba un dato: escribe una nota en docs/notas/',
    'codigo': 'lógica incorrecta: mira si faltaba un caso en la spec',
    'prueba': 'la prueba no comprobaba lo que decía',
    'app': 'pasaba las pruebas pero no funcionaba: revisa docs/arranque.md',
    'seguridad': 'añade la regla a docs/security.md',
    'entorno': 'herramientas o configuración: bash scripts/harness doctor',
}
UNKNOWN = 'sin-clasificar'


def rows():
    if not LOG.is_file():
        return []
    found = [line.split('\t') for line in LOG.read_text(encoding='utf8').splitlines()]
    return [row for row in found if len(row) == 5]


def record(feature, report=None):
    text = Path(report or f'progress/review_{feature}.md').read_text(encoding='utf8')
    if not re.search(r'^\W*Veredicto:\W*RECHAZADO\W*$', text, re.M | re.I):
        sys.exit('El informe no tiene «Veredicto: RECHAZADO». No se anota nada.')
    match = re.search(r'^\W*Causa:\W*([a-záéíóú]+)', text, re.M | re.I)
    cause = match[1].lower().replace('ó', 'o') if match else ''
    cause = cause if cause in CAUSES else UNKNOWN
    body = re.search(r'^## Motivos[ \t]*\n(.*?)(?=^## |\Z)', text, re.M | re.S)
    reason = ' '.join(body[1].split())[:160] if body else ''
    # El mismo informe leído dos veces es un solo rechazo.
    digest = hashlib.sha256((feature+'\0'+text).encode('utf8')).hexdigest()[:16]
    if any(row[4] == digest for row in rows()):
        return
    LOG.parent.mkdir(exist_ok=True)
    with LOG.open('a', encoding='utf8') as output:
        output.write('\t'.join((date.today().isoformat(), feature, cause, reason, digest))+'\n')
    print(f'Rechazo anotado: {feature} · {cause}')


def summary():
    found = rows()
    if not found:
        return
    print(f'Rechazos: {len(found)} en {len({row[1] for row in found})} feature(s)')
    for cause, count in Counter(row[2] for row in found).most_common():
        hint = CAUSES.get(cause, 'el informe no traía una «Causa:» válida')
        last = [row for row in found if row[2] == cause][-1]
        print(f'  {count} · {cause}: {hint}')
        print(f'      último: {last[0]} {last[1]} · {last[3] or "sin motivo escrito"}')
    print()


if __name__ == '__main__':
    try:
        {'record': record, 'summary': summary}[sys.argv[1]](*sys.argv[2:])
    except (OSError, ValueError, TypeError, KeyError, IndexError):
        sys.exit('Uso: harness reject <feature>. Necesita progress/review_<feature>.md.')
