#!/usr/bin/env bash
: "${state:?}" "${ledger:?}"
case "$1" in
  *-sub)
    fake_subscriptions
    team quota claude included 15
    team quota codex included 15 ;;
esac
case "$1" in
E2*)
  if [ "$1" = E2-sub ]; then echo HARNESS_PROFILE=full >>init.config.sh; fi
  budget 200
  printf 'trabaja\ntrabaja\n' >"$FAKE/plan/a-reviewer"
  team start a claude && team review a codex || fail 'primera revisión'
  cp "$state" "$FAKE/before"
  : >"$FAKE/log"
  team review a codex || fail 'repetición'
  counts 2 0
  cmp "$FAKE/before" "$state" || fail 'cambió el turno'
  assert_contains "$OUTPUT_FILE" 'p2'
  touch "$FAKE/no-reply"
  if team review a codex; then fail 'se ignoró la incertidumbre'; fi
  rm "$FAKE/no-reply"
  git -C "$TMP_COPIES/a" commit --allow-empty -qm otra-version
  if team review a codex; then fail 'se ignoró un cambio de versión'; fi
  refute_contains "$FAKE/log" 'tab close'
  refute_contains "$FAKE/log" 'tab create'
  [ "$(awk '{n+=$6} END{print n}' "$ledger")" = 100 ] || fail 'saldo duplicado'
  counts 2 0 ;;
E4*)
  cat >docs/team-models.json <<'JSON'
{"claude":{"light":"small","standard":"medium","complex":"big"},
 "codex":{"light":"x-small","standard":"x","complex":"x-big"}}
JSON
  mkdir cases
  printf 'import unittest\nclass Demo(unittest.TestCase):\n    def test_ok(self): self.assertTrue(True)\n' >cases/test_demo.py
  cat >>init.config.sh <<'CONFIG'
TEAM_MODEL_ROUTING=1
TEAM_ADAPTIVE_ROUTING=1
TEAM_TRACK_USAGE=1
HARNESS_PROFILE=lite
TEST_CMD='python3 -I lib/harness/unittest_tap.py discover -s cases'
CONFIG
  if [ "$1" = E4-history ]; then
    for f in b c d; do spec "$f"; done
    features '[{"id":1,"name":"a","status":"spec_ready","files_affected":["a"]},{"id":2,"name":"b","status":"spec_ready","files_affected":["b"]},{"id":3,"name":"c","status":"spec_ready","files_affected":["c"]},{"id":4,"name":"d","status":"spec_ready","files_affected":["d"]}]'
  fi
  budget 600
  if [ "$1" = E4 ]; then
    team run || fail 'cola externa'
  elif [ "$1" = E4-sub ]; then
    team start a claude && team review a codex && team integrate a --strict || fail 'cierre manual'
  else
    for f in a b c; do
      team start "$f" claude || fail 'inicio'
      if [ "$f" != b ]; then
        echo rechaza >"$FAKE/plan/$f-reviewer"
        team review "$f" codex && team fix "$f" claude || fail 'rechazo válido'
      fi
      team review "$f" codex && team integrate "$f" --strict || fail 'integración'
    done
    team model d implementer claude || fail 'selección adaptativa'
    assert_contains "$OUTPUT_FILE" 'medium'
    assert_contains "$OUTPUT_FILE" 'fallos-recientes'
    HARNESS_PROFILE=full team model d implementer claude
    assert_contains "$OUTPUT_FILE" 'big'
  fi
  n="$(wc -l <"$ledger")"
  [ "$1" = E4-history ] || [ "$n" -eq 2 ] || fail 'se esperaban dos rondas'
  [ "$(find .agent-team/usage -name outcome.tsv | wc -l)" -eq "$n" ] || fail 'faltan resultados'
  while read -r rid _ _ role _; do
    result=".agent-team/usage/$rid/outcome.tsv"
    [ "$(wc -l <"$result")" -eq 1 ] || fail 'resultado duplicado'
    if [ "$role" = reviewer ]; then grep -q '^ok' "$result" || fail 'revisor penalizado'; fi
  done <"$ledger"
  [ ! -d "$TMP_COPIES/a" ] || fail 'Python retuvo la copia' ;;
esac
