#!/usr/bin/env bash
# harness context: el paquete por feature, el índice para Obsidian y lo que
# queda fuera del grafo de código.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/harness-context-test.XXXXXX")"
APP="$TMP_DIR/app"
OUT="$TMP_DIR/salida"
trap 'rm -rf "$TMP_DIR"' EXIT

fail() {
  printf 'FAIL: %s\n' "$1" >&2
  [ ! -f "$OUT" ] || cat "$OUT" >&2
  exit 1
}
has() { grep -Fq -- "$1" "$OUT" || fail "falta: $1"; }
hasnt() { if grep -Fq -- "$1" "$OUT"; then fail "sobra: $1"; fi; }

command -v python3 >/dev/null 2>&1 || { echo 'SKIP: harness context necesita python3'; exit 0; }
mkdir -p "$APP"
bash "$ROOT_DIR/apply-template.sh" "$APP" tienda >/dev/null 2>&1
cd "$APP"
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t.invalid GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t.invalid
unset GRAPHIFY_OUT
context() { bash scripts/harness context "$@" >"$OUT" 2>&1; }

# Un proyecto recién instalado no tiene features
context || fail 'el índice falla sin features'
has 'Ninguna.'

mkdir -p src/pagos src/api specs/pagos graphify-out
printf 'uno\ndos\n' >src/pagos/cobro.py
printf 'uno\n' >src/api/cobros.py
cat >feature_list.json <<'JSON'
[{"id":1,"name":"catalogo","status":"done"},
 {"id":2,"name":"pagos","status":"in_progress","priority":"P1","description":"Cobrar un pedido",
  "depends_on":["catalogo"],"files_affected":["src/pagos/","src/api/nuevo.py"]},
 {"id":3,"name":"informes","status":"pending","acceptance_criteria":["Se exporta a CSV"]}]
JSON
cat >specs/pagos/requirements.md <<'MD'
---
feature: "pagos"
status: draft
---

# Requisitos

## Requisitos funcionales

- **R1**: WHEN el cliente confirma THE SYSTEM SHALL cobrar
  con dos decimales
- **R2**: IF la pasarela falla THEN THE SYSTEM SHALL conservar el pedido

```markdown
## Esto es un ejemplo, no un apartado
```

## Fuera de alcance

- Reembolsos

## Aprobación

- [ ] Aprobado por humano (fecha: ____-__-__)
MD
printf '| Requisito | Test | Commit |\n|---|---|---|\n| R1 | t::R1 | abc |\n| R2 | pendiente | pendiente |\n' >specs/pagos/traceability.md
printf '# Diseño\n\n## Decisiones\n\nx\n' >specs/pagos/design.md
printf -- '---\nresumen: "Más de dos decimales: rechazo"\narchivos: [src/pagos/**]\n---\nx\n' >docs/notas/decimales.md
printf -- '---\nresumen: Nota por lista\narchivos:\n  - src/informes/\nfeatures:\n  - pagos\n---\nx\n' >docs/notas/lista.md
printf -- '---\nresumen: Ajena\narchivos: [src/otra/]\n---\nx\n' >docs/notas/ajena.md
cat >graphify-out/graph.json <<'JSON'
{"nodes":[{"id":"a","source_file":"src/pagos/cobro.py"},{"id":"b","source_file":"src/api/cobros.py"}],
 "links":[{"source":"b","target":"a"},{"source":"a","target":"a"}]}
JSON
git init -q
git add -A
git commit -qm inicio

# Sin aprobar, el paquete lo dice antes que los requisitos
context pagos || fail 'paquete del implementer'
has '**Sin aprobación humana: no se implementa todavía.**'
sed 's/- \[ \] Aprobado por humano (fecha: ____-__-__)/- [x] Aprobado por humano (fecha: 2026-12-20)/' specs/pagos/requirements.md >"$TMP_DIR/f"
cat "$TMP_DIR/f" >specs/pagos/requirements.md
context pagos implementer || fail 'paquete del implementer'
has 'Aprobados por el humano el 2026-12-20.'
hasnt 'Sin aprobación humana'
has '- **R1**: WHEN el cliente confirma THE SYSTEM SHALL cobrar'
has '  con dos decimales'
has 'Pendientes según `specs/pagos/traceability.md`: R2'
has 'Fuera de alcance L18-21'
hasnt 'Esto es un ejemplo'
has '- `src/pagos/cobro.py` · 2 líneas · lo usan: src/api/cobros.py'
has 'Por crear: src/api/nuevo.py'
has '`docs/notas/decimales.md`: Más de dos decimales: rechazo'
has '`docs/notas/lista.md`: Nota por lista'
hasnt 'Ajena'
has 'Hay 1 más sin relación directa'
has '- `docs/product.md`: pending, sin contenido que leer'
has '- `docs/architecture.md` ('
hasnt 'verification.md'
hasnt 'Reglas duras'
[ "$(wc -c <"$OUT")" -lt 6000 ] || fail 'el paquete creció demasiado'
# Las líneas que da son las del documento
range="$(sed -n 's/.*`docs\/conventions.md`.*Tests L\([0-9]*\)-.*/\1/p' "$OUT")"
[ -n "$range" ] && [[ "$(sed -n "${range}p" docs/conventions.md)" = '## Tests'* ]] || fail 'las líneas no apuntan al apartado'

# Revisor y autor de specs ven lo suyo
echo informe >progress/impl_pagos.md
context pagos reviewer || fail 'paquete del revisor'
has '`progress/impl_pagos.md`'
has '`CHECKPOINTS.md`'
context informes spec_author || fail 'paquete del autor'
has 'Criterio: Se exporta a CSV'
has '`docs/specs.md`'

# Con --reglas se añaden las de AGENTS.md (clientes que no lo cargan solos)
context pagos implementer --reglas || fail 'reglas'
has 'Nunca leas secretos'

for bad in nada ../pagos; do
  if context "$bad"; then fail "aceptó la feature $bad"; fi
done
if context pagos jefe; then fail 'aceptó un rol inventado'; fi

# Un grafo roto no impide trabajar
echo '{' >graphify-out/graph.json
context pagos || fail 'un grafo ilegible detuvo el paquete'
has '- `src/pagos/cobro.py` · 2 líneas'

# Índice: se regenera, no se versiona y enlaza lo que existe
context || fail 'índice'
cmp -s "$OUT" docs/INDICE.md || fail 'el índice guardado no es el mostrado'
has '- [[specs/pagos/requirements|pagos]] · in_progress · P1 · depende de catalogo · Cobrar un pedido'
has '1 de 3 features terminadas.'
has '[[docs/notas/decimales|decimales]]: Más de dos decimales: rechazo'
hasnt '[[docs/INDICE'
git check-ignore -q docs/INDICE.md || fail 'el índice debe quedar fuera de Git'
grep -o '\[\[[^]|]*' docs/INDICE.md | cut -c3- | while IFS= read -r target; do
  [ -f "$target.md" ] || { echo "enlace roto: $target" >&2; exit 1; }
done || fail 'el índice tiene enlaces rotos'

# En la copia de un agente no se deja ningún archivo nuevo
rm docs/INDICE.md
mkdir .agent-team
echo x >.agent-team/encargo.md
context || fail 'índice en una copia'
[ ! -e docs/INDICE.md ] || fail 'escribió fuera de lo registrado'
rm -r .agent-team

# Obsidian: ajustes solo si la bóveda no tiene los suyos
context --obsidian || fail 'obsidian'
grep -q userIgnoreFilters .obsidian/app.json || fail 'faltan las exclusiones'
[ -f docs/INDICE.md ] || fail 'obsidian no escribió el índice'
echo '{"mio":1}' >.obsidian/app.json
context --obsidian || fail 'obsidian con ajustes'
grep -qx '{"mio":1}' .obsidian/app.json || fail 'pisó los ajustes del usuario'
[ -f docs/tablero.base ] || fail 'falta el tablero'

# Cada archivo del harness queda fuera del grafo; el código propio, dentro
for file in scripts/*; do
  grep -Fxq "/$file" .graphifyignore || fail "$file entraría en el grafo del proyecto"
done
git -c core.excludesFile="$PWD/.graphifyignore" check-ignore -q --no-index lib/harness/routing.py || fail 'lib/harness entraría en el grafo'
if git -c core.excludesFile="$PWD/.graphifyignore" check-ignore -q --no-index scripts/propio.py; then fail 'se excluye código del proyecto'; fi

echo 'PASS: contexto, índice y grafo'

# El límite de presentación nunca decide qué rutas y notas se relacionan.
mkdir -p modulo
for i in {1..20}; do printf 'base\n' >"modulo/f$i.py"; done
cat >feature_list.json <<'JSON'
[{"id":1,"name":"pagos","status":"in_progress","files_affected":["modulo/*"]}]
JSON
for i in {1..12}; do
  printf -- '---\nresumen: Nota general %s\nfeatures: [pagos]\n---\n' "$i" >"docs/notas/g$i.md"
done
cat >docs/notas/z.md <<'MD'
---
resumen: Dato de f9
archivos: [modulo/f9.py]
fuente: revisión local
sustituye: [anterior]
---
MD
printf -- '---\nresumen: No vigente\nfeatures: [pagos]\nvigente_hasta: 2001-01-01\n---\n' >docs/notas/vieja.md
printf -- '---\nresumen: Dato antiguo\nfeatures: [pagos]\n---\n' >docs/notas/anterior.md
git add -A && git commit -qm base
echo 'def cobrar(total): return total' > modulo/f9.py
context pagos || fail 'contexto del cambio local'
has 'modulo/f9.py'
has 'Dato de f9'
hasnt 'No vigente'
hasnt 'Dato antiguo'
has 'anterior.md'
has '--all'
git commit -qam cambio
context pagos reviewer --since HEAD~1 --explain --symbol cobrar || fail 'contexto para el equipo'
has 'modulo/f9.py'
has 'cobrar'
has 'L1'
has 'Dato de f9'
has 'revisión local'
has 'R2'
has 'modificado'
context pagos --all || fail 'índice ampliado'
has 'modulo/f9.py'
has 'Nota general 12'
has 'Dato de f9'
hasnt 'No vigente'
hasnt 'Dato antiguo'
context pagos --budget 20 --reglas || fail 'presupuesto estrecho'
has 'Nunca leas secretos'
has '**R1**: WHEN'
has '**R2**: IF'
has 'presupuesto'
hasnt 'Nota general'
context pagos --budget 500 || fail 'presupuesto con margen'
[ "$(wc -c <"$OUT")" -le 2000 ] || fail 'superó el presupuesto con margen'
has '**R1**: WHEN'
has 'con dos decimales'
has '**R2**: IF'
has '--all'
echo 'def cobrar_secreto(): pass' > modulo/.env
ln -s .env modulo/enlace.py
echo 'def caso_nuevo(): pass' > modulo/nuevo.py
context pagos --all --symbol cobrar_secreto || fail 'archivos nuevos y enlaces'
has 'modulo/nuevo.py'
hasnt 'modulo/.env'
hasnt 'modulo/enlace.py'
context pagos --failed modulo/f8.py || fail 'prueba fallida'
has 'modulo/f8.py'
for option in '--budget -1' '--budget abc' '--since inexistente' '--since --version' '--symbol .*' '--failed ../x'; do
  # shellcheck disable=SC2086
  if context pagos $option; then fail "aceptó $option"; fi
done
echo 'PASS: contexto por cambio, presupuesto, señales y vigencia de notas'

# El resumen enlaza los casos declarados sin acreditarlos y conserva decisiones.
printf '\n- [x] D1 (R1) | ¿Redondear? | Sí | ADR-12\n' >>specs/pagos/requirements.md
printf '| R1 | modulo/f8.py::test_R1; modulo/f9.py::test_otro | abc |\n' >specs/pagos/traceability.md
context pagos --failed modulo/f8.py || fail 'relación entre caso y requisito'
has 'R1 · `modulo/f8.py::test_R1`'
hasnt 'test_otro'
context pagos --budget 10 || fail 'las decisiones son obligatorias'
has 'D1 (R1)'

# El consumidor entra aunque esté al final de la lista, salvo si el grafo es obsoleto.
echo otro >>modulo/f1.py
cat > graphify-out/graph.json <<JSON
{"built_at_commit":"$(git rev-parse HEAD)",
 "nodes":[{"id":"a","source_file":"modulo/f1.py"},{"id":"b","source_file":"modulo/f8.py"}],
 "links":[{"source":"b","target":"a"}]}
JSON
context pagos --explain || fail 'consumidor de un cambio'
has 'modulo/f8.py` · 1 líneas · usa: modulo/f1.py · consumidor'
sed 's/"built_at_commit":"[a-f0-9]*"/"built_at_commit":"0000000000"/' graphify-out/graph.json >"$TMP_DIR/sin-base"
cat "$TMP_DIR/sin-base" >graphify-out/graph.json
context pagos --explain || fail 'grafo obsoleto'
has 'Grafo de otra revisión'
hasnt 'usa: modulo/f1.py'

echo 'PASS: decisiones, trazabilidad local y consumidores'
