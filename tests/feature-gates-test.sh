#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GATE_SCRIPT="$ROOT_DIR/template/scripts/validate-feature-gates"
TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/harness-feature-gates-test.XXXXXX")"
FEATURE_DIR="$TMP_DIR/specs/example"
OUTPUT_FILE="$TMP_DIR/output.log"

cleanup() {
  rm -rf "$TMP_DIR"
}
trap cleanup EXIT

fail() {
  printf 'FAIL: %s\n' "$1" >&2
  if [ -f "$OUTPUT_FILE" ]; then
    cat "$OUTPUT_FILE" >&2
  fi
  exit 1
}

write_approved_requirements() {
  cat >"$FEATURE_DIR/requirements.md" <<'MARKDOWN'
---
feature: "example"
status: approved
---

# Requisitos

- **R1**: WHEN ocurre algo THE SYSTEM SHALL responder
- **R2**: IF hay un error THEN THE SYSTEM SHALL rechazarlo

## Aprobación

- [x] Aprobado por humano (fecha: 2026-07-28)
MARKDOWN
}

write_complete_traceability() {
  cat >"$FEATURE_DIR/traceability.md" <<'MARKDOWN'
| Requisito | Test (archivo::nombre) | Commit (hash + mensaje) |
|---|---|---|
| R1 | tests/example.test::R1 | abc123 feat(example): responder (R1) |
| R2 | tests/example.test::R2 | def456 feat(example): rechazar (R2) |
MARKDOWN
}

run_gate() {
  (
    cd "$TMP_DIR"
    bash "$GATE_SCRIPT" example "$1"
  ) >"$OUTPUT_FILE" 2>&1
}

expect_rejection() {
  local status="$1"
  local expected="$2"

  if run_gate "$status"; then
    fail "el gate aceptó un fixture inválido para $status"
  fi
  grep -Fq "$expected" "$OUTPUT_FILE" ||
    fail "el gate no explicó el rechazo; se esperaba: $expected"
}

mkdir -p "$FEATURE_DIR"

write_approved_requirements
run_gate spec_ready ||
  fail "una feature spec_ready aprobada fue rechazada"

run_gate in_progress ||
  fail "una feature in_progress aprobada fue rechazada"

write_complete_traceability
run_gate "done" ||
  fail "una feature done con trazabilidad completa fue rechazada"

sed 's/status: approved/status: draft/' \
  "$FEATURE_DIR/requirements.md" >"$FEATURE_DIR/requirements.tmp"
mv "$FEATURE_DIR/requirements.tmp" "$FEATURE_DIR/requirements.md"
expect_rejection spec_ready 'status: approved'
expect_rejection in_progress 'status: approved'

write_approved_requirements
sed 's/- \[x\]/- [ ]/' \
  "$FEATURE_DIR/requirements.md" >"$FEATURE_DIR/requirements.tmp"
mv "$FEATURE_DIR/requirements.tmp" "$FEATURE_DIR/requirements.md"
expect_rejection in_progress 'aprobación humana'

write_approved_requirements
sed 's/2026-07-28/____-__-__/' \
  "$FEATURE_DIR/requirements.md" >"$FEATURE_DIR/requirements.tmp"
mv "$FEATURE_DIR/requirements.tmp" "$FEATURE_DIR/requirements.md"
expect_rejection in_progress 'fecha YYYY-MM-DD'

write_approved_requirements
write_complete_traceability
sed 's/tests\/example.test::R2/pendiente/' \
  "$FEATURE_DIR/traceability.md" >"$FEATURE_DIR/traceability.tmp"
mv "$FEATURE_DIR/traceability.tmp" "$FEATURE_DIR/traceability.md"
expect_rejection "done" 'filas incompletas'

write_complete_traceability
sed '/| R2 |/d' \
  "$FEATURE_DIR/traceability.md" >"$FEATURE_DIR/traceability.tmp"
mv "$FEATURE_DIR/traceability.tmp" "$FEATURE_DIR/traceability.md"
expect_rejection "done" 'exactamente una fila'
grep -Fq 'Sin fila: R2.' "$OUTPUT_FILE" || fail "el rechazo debía decir qué requisito no tiene fila"
# El desajuste se avisa ya al aprobar la spec, sin bloquear
run_gate spec_ready || fail "un desajuste de trazabilidad no debía bloquear spec_ready"
grep -Fq 'no se podrá cerrar. Sin fila: R2.' "$OUTPUT_FILE" || fail "spec_ready debía avisar de la fila que falta"

# Formas reales de escribir un requisito: ninguna pasa inadvertida
for form in '- **R2** **(supuesto)**: THE SYSTEM SHALL y' '- **R2:** THE SYSTEM SHALL y' '* **R2** (pregunta 1): THE SYSTEM SHALL y'; do
  write_approved_requirements
  awk -v form="$form" '/\*\*R2\*\*/ { print form; next } { print }' "$FEATURE_DIR/requirements.md" >"$FEATURE_DIR/requirements.tmp"
  mv "$FEATURE_DIR/requirements.tmp" "$FEATURE_DIR/requirements.md"
  grep -Fq -- "$form" "$FEATURE_DIR/requirements.md" || fail "la prueba no cambió R2"
  expect_rejection "done" 'Sin fila: R2.'
  write_complete_traceability
  run_gate "done" || fail "no reconoció el requisito: $form"
  sed '/| R2 |/d' "$FEATURE_DIR/traceability.md" >"$FEATURE_DIR/traceability.tmp"
  mv "$FEATURE_DIR/traceability.tmp" "$FEATURE_DIR/traceability.md"
done

# La aprobación cubre lo que se aprobó: si los requisitos cambian después del
# commit que la trae, la feature no puede seguir hasta que el humano la renueve
if command -v git >/dev/null 2>&1; then
  write_approved_requirements
  write_complete_traceability
  (
    cd "$TMP_DIR"
    git init -q . && git add -A &&
      git -c user.name=t -c user.email=t@t.invalid commit -qm aprobada
  ) || fail "no se pudo preparar el repositorio de prueba"
  run_gate in_progress || fail "una spec aprobada sin cambios fue rechazada"
  # Espacios al final y CRLF no cambian lo aprobado
  sed 's/responder$/responder  /' "$FEATURE_DIR/requirements.md" >"$FEATURE_DIR/requirements.tmp"
  mv "$FEATURE_DIR/requirements.tmp" "$FEATURE_DIR/requirements.md"
  run_gate in_progress || fail "un espacio al final no debía invalidar la aprobación"
  sed 's/THE SYSTEM SHALL responder/THE SYSTEM SHALL responder y avisar/' "$FEATURE_DIR/requirements.md" >"$FEATURE_DIR/requirements.tmp"
  mv "$FEATURE_DIR/requirements.tmp" "$FEATURE_DIR/requirements.md"
  expect_rejection in_progress 'los requisitos cambiaron después de la aprobación'
  expect_rejection spec_ready 'actualiza la línea «Aprobado por humano»'
  # Una feature ya cerrada solo avisa
  run_gate "done" || fail "una feature done con la spec retocada solo debía avisar"
  grep -Fq 'Aviso' "$OUTPUT_FILE" || fail "done debía avisar del cambio tras la aprobación"
  # Lo mismo, ya con commit: sigue sin cubrirlo la aprobación anterior
  (cd "$TMP_DIR" && git add -A && git -c user.name=t -c user.email=t@t.invalid commit -qm 'retoca R1')
  expect_rejection in_progress 'los requisitos cambiaron después de la aprobación'
  # El humano lo revisa y renueva la aprobación (el mismo día, con una nota)
  sed 's/(fecha: 2026-07-28)/(fecha: 2026-07-28) revisada/' "$FEATURE_DIR/requirements.md" >"$FEATURE_DIR/requirements.tmp"
  mv "$FEATURE_DIR/requirements.tmp" "$FEATURE_DIR/requirements.md"
  run_gate in_progress || fail "la aprobación renovada debía cubrir los requisitos nuevos"
  (cd "$TMP_DIR" && git add -A && git -c user.name=t -c user.email=t@t.invalid commit -qm 'renueva aprobación')
  run_gate in_progress || fail "la aprobación renovada con commit debía cubrir los requisitos nuevos"
  # Un requisito nuevo también cuenta
  printf -- '- **R3**: THE SYSTEM SHALL algo más\n' >>"$FEATURE_DIR/requirements.md"
  expect_rejection in_progress 'los requisitos cambiaron'
  rm -rf "$TMP_DIR/.git"
fi

# Aprobación firmada: con APPROVERS solo vale si la trae un commit firmado por ellos
if command -v git >/dev/null 2>&1 && command -v ssh-keygen >/dev/null 2>&1; then
  write_approved_requirements
  write_complete_traceability
  KEYS="$TMP_DIR/.claves"
  mkdir -p "$KEYS"
  ssh-keygen -q -t ed25519 -N '' -C humana -f "$KEYS/humana"
  ssh-keygen -q -t ed25519 -N '' -C agente -f "$KEYS/agente"
  printf 'humana@ejemplo.invalid %s\nagente@ejemplo.invalid %s\n' "$(cat "$KEYS/humana.pub")" "$(cat "$KEYS/agente.pub")" >"$KEYS/allowed"
  printf 'APPROVERS="humana@ejemplo.invalid"\n' >"$TMP_DIR/init.config.sh"
  gitc() { (cd "$TMP_DIR" && git -c user.name=t -c user.email=t@t.invalid -c gpg.format=ssh -c gpg.ssh.allowedSignersFile="$KEYS/allowed" "$@"); }
  (cd "$TMP_DIR" && git init -q . && printf '.claves/\n' >.gitignore)
  expect_rejection in_progress 'haz commit firmado'
  gitc add -A && gitc commit -qm 'sin firma'
  (cd "$TMP_DIR" && git config gpg.format ssh && git config gpg.ssh.allowedSignersFile "$KEYS/allowed")
  expect_rejection in_progress 'sin firma válida de APPROVERS'
  run_gate "done" || fail "una feature done sin firma solo debía avisar"
  # Firmado por una identidad que no está en APPROVERS: tampoco
  sed 's/(fecha: 2026-07-28)/(fecha: 2026-07-29)/' "$FEATURE_DIR/requirements.md" >"$FEATURE_DIR/requirements.tmp" && mv "$FEATURE_DIR/requirements.tmp" "$FEATURE_DIR/requirements.md"
  gitc -c user.signingkey="$KEYS/agente" commit -qam 'firma el agente' -S
  expect_rejection in_progress 'agente@ejemplo.invalid'
  # Firmado por la humana de la lista: vale
  sed 's/(fecha: 2026-07-29)/(fecha: 2026-07-30)/' "$FEATURE_DIR/requirements.md" >"$FEATURE_DIR/requirements.tmp" && mv "$FEATURE_DIR/requirements.tmp" "$FEATURE_DIR/requirements.md"
  gitc -c user.signingkey="$KEYS/humana" commit -qam 'aprueba la humana' -S
  run_gate in_progress || fail "la aprobación firmada por APPROVERS debía valer"
  rm -rf "$TMP_DIR/.git" "$TMP_DIR/init.config.sh" "$KEYS" "$TMP_DIR/.gitignore"
fi

printf 'PASS: gates de aprobación humana y trazabilidad verificados\n'
