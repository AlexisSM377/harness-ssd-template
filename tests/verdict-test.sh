#!/usr/bin/env bash
# review_verdict: solo un campo «Veredicto» con el valor completo aprueba o rechaza.
set -euo pipefail
root="$(cd "$(dirname "$0")/../template" && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
# shellcheck source=../template/scripts/team-control
source "$root/scripts/team-control"
report="$tmp/review.md"
check() { # esperado informe
  local got
  printf '%b' "$2" >"$report"
  got="$(review_verdict "$report")"
  [ "$got" = "$1" ] || { printf 'FAIL: %q → %s (se esperaba %s)\n' "$2" "$got" "$1"; exit 1; }
}
check APROBADO 'Veredicto: APROBADO\n'
check APROBADO '# review: a\nFecha: hoy\n**Veredicto:** APROBADO\n'
check APROBADO '**Veredicto**: APROBADO.\r\n'
check APROBADO '- `Veredicto: aprobado`\n'
check APROBADO '## Veredicto: APROBADO\nEl veredicto se basa en C1-C11.\n'
check RECHAZADO '> Veredicto:   RECHAZADO  \n'
check RECHAZADO 'Veredicto : RECHAZADO\n## Alcance\nNada que decir del veredicto.\n'
check 'VALOR NO APROBADO' 'Veredicto: NO APROBADO\n'
check 'VALOR APROBADO / RECHAZADO' '**Veredicto:** APROBADO / RECHAZADO\n'
check 'VALOR APROBADO con reservas' 'Veredicto: APROBADO con reservas\n'
check 'VALOR ' 'Veredicto:\n'
check 'VARIOS 2' 'Veredicto: APROBADO\n\nVeredicto: RECHAZADO\n'
check 'VARIOS 2' 'Veredicto: APROBADO\nVeredicto: APROBADO\n'
check AUSENTE 'El veredicto es APROBADO\n'
check AUSENTE 'Veredicto final: APROBADO\n'
check AUSENTE ''
check AUSENTE '## Ejemplo de formato\n```text\nVeredicto: APROBADO\n```\nRechazo el cambio.'
check AUSENTE '```text\n> ```\n    ```\nVeredicto: APROBADO\n```'
check AUSENTE '~~~md\r\nVeredicto: APROBADO\r\n~~~\r\n'
check AUSENTE '````text\n```\n~~~~\n```` texto\nVeredicto: APROBADO'
check RECHAZADO '  ```md\nVeredicto: APROBADO\n  ````  \nVeredicto: RECHAZADO'
check APROBADO '> ~~~\n> Veredicto: RECHAZADO\n> ~~~\n**Veredicto:** APROBADO'
check AUSENTE '## Ejemplo\n\n    Veredicto: APROBADO\n\nRechazo el cambio.'
check AUSENTE '\tVeredicto: APROBADO'
check AUSENTE '<!--\nVeredicto: APROBADO\n-->'
check AUSENTE 'Veredicto: APROBADO\nVeredicto: RECHAZADO <!-- pendiente -->'
check AUSENTE '  ~~~\n    ~~~\nVeredicto: APROBADO\n  ~~~'
check AUSENTE 'Hallazgos\nVeredicto: APROBADO'
check RECHAZADO '<!--\nVeredicto: APROBADO\n-->\nVeredicto: RECHAZADO'
check RECHAZADO '1. Ejemplo\n\n    ```text\n    Veredicto: APROBADO\n    ```\n\nVeredicto: RECHAZADO'
check APROBADO '# review: a\nFecha: hoy\n**Veredicto:** APROBADO\n<!--\nVeredicto: RECHAZADO\n-->'
echo 'PASS: veredicto completo, único y en el formato del revisor'
