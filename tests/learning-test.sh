#!/usr/bin/env bash
# Lo que el harness aprende: causas de rechazo, notas dudosas y firmas.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/harness-learning.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
out="$tmp/salida"
fail() { cat "$out" >&2; echo "FAIL: $*" >&2; exit 1; }
has() { grep -Fq -- "$1" "$out" || fail "falta: $1"; }
hasnt() { if grep -Fq -- "$1" "$out"; then fail "sobra: $1"; fi; }
harness() { bash scripts/harness "$@" >"$out" 2>&1; }
unset GRAPHIFY_OUT
git init -q "$tmp/app"
bash "$root/apply-template.sh" "$tmp/app" tienda >/dev/null 2>&1
cd "$tmp/app"
git config user.name t && git config user.email t@example.invalid && git config commit.gpgsign false

# Rechazos
harness report || fail 'informe vacío'
hasnt 'Rechazos'
printf '# review: pagos\n**Veredicto:** RECHAZADO\nCausa: código\n\n## Motivos\nR2 falla\tcon cero\n\n## Otro\najeno\n' >progress/review_pagos.md
harness reject pagos || fail 'anotar'
has 'pagos · codigo'
harness reject pagos || fail 'repetir'
printf 'Veredicto: RECHAZADO\nCausa: mala suerte\n' >progress/review_envios.md
harness reject envios || fail 'causa inventada'
harness report || fail 'informe'
has 'Rechazos: 2 en 2 feature(s)'
has '1 · codigo'
has 'pagos · R2 falla con cero'
has '1 · sin-clasificar'
hasnt 'ajeno'
printf 'Veredicto: APROBADO\n' >progress/review_pagos.md
if harness reject pagos; then fail 'anotó una aprobación'; fi
if harness reject ausente; then fail 'anotó sin informe'; fi
[ "$(wc -l <.agent-team/rejections.tsv | tr -d ' ')" = 2 ] || fail 'filas de más'
git check-ignore -q .agent-team/rejections.tsv || fail 'el registro se versionaría'

# Firmas
mkdir -p src
cat >src/cobro.py <<'PY'
class Cobro:
    def pagar(self, total: int, moneda='EUR') -> bool:
        secreto_del_cuerpo = 1
        return True


async def enviar(destino): ...
PY
cat >src/api.ts <<'TS'
// function comentada() {}
export async function cobrar(total: number): Promise<void> {
  const interno = 1
}
export const doble = (n: number) => n * 2
export interface Pedido {
  id: string
}
TS
echo 'def roto(' >src/roto.py
cat >feature_list.json <<'JSON'
[{"id":1,"name":"pagos","status":"pending","files_affected":["src/"]}]
JSON
harness context pagos --outline || fail 'firmas'
has "L2 \`def Cobro.pagar(self, total: int, moneda='EUR') -> bool\`"
has 'L7 `def enviar(destino)`'
has 'L2 `export async function cobrar(total: number): Promise<void>`'
has 'L5 `export const doble'
has 'L6 `export interface Pedido`'
hasnt 'secreto_del_cuerpo'
hasnt 'comentada'
hasnt 'interno'
harness context pagos || fail 'sin firmas'
hasnt 'Firmas'

# Notas
harness notes || fail 'sin notas'
has 'nada que revisar'
export GIT_AUTHOR_DATE=2026-01-10T12:00:00Z GIT_COMMITTER_DATE=2026-01-10T12:00:00Z
git add -A && git commit -qm base
note() { printf -- '---\nresumen: x\n%s\n---\n' "$2" >"docs/notas/$1.md"; }
note vigente $'archivos: [src/cobro.py]\nfecha: 2026-01-10'
note atrasada $'archivos: [src/**]\nfecha: 2026-01-10'
note huerfana $'archivos: [src/borrado.py]\nfecha: 2026-01-10\nsustituye: [previa]'
note previa $'features: [pagos]\nfecha: 2026-01-10\nvigente_hasta: 2001-01-01'
note perdida 'fecha: pronto'
echo '// cambio' >>src/api.ts
export GIT_AUTHOR_DATE=2026-02-10T12:00:00Z GIT_COMMITTER_DATE=2026-02-10T12:00:00Z
git commit -qm cambio -- src/api.ts
harness notes || fail 'revisar notas'
hasnt 'vigente.md'
has '`docs/notas/atrasada.md`: cambió después de la nota: src/api.ts'
has '`docs/notas/huerfana.md`: ya no existe src/borrado.py'
has '`docs/notas/previa.md`: caducó el 2001-01-01 · otra nota la sustituye'
has 'perdida.md`: sin archivos ni features: ningún agente la recibe · sin fecha válida'
echo 'PASS: rechazos, firmas y notas'
