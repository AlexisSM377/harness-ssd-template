#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
source_dir="$PWD"
cp delivery-test.sh shards.py delivery-times.tsv "$tmp"
cd "$tmp"
# Emplear el inventario de la suite real sin repetir las compilaciones.
cat >agent-team-test.sh <<'STUB'
[ "$1" = revision ] && [ -n "$2" ]
STUB
HARNESS_TEST_PART=1/1 bash delivery-test.sh >original
for system in Linux macOS; do
  for part in 1 2; do
    RUNNER_OS="$system" HARNESS_TEST_PART="$part/2" bash delivery-test.sh >"$system-$part"
  done
done
python3 -IB - <<'PY'
from pathlib import Path
import sys
sys.path.insert(0, '.')
from shards import history, distribute

def ids(path):
    lines = Path(path).read_text().splitlines()
    passed = [l[6:] for l in lines if l.startswith('PASS: ')]
    measured = [l.split('\t')[2] for l in lines if l.startswith('TIME\t')]
    assert passed == measured
    return passed

all_cases = ids('original')
assert len(all_cases) == len(set(all_cases)) == 133
for system in ['Linux', 'macOS']:
    weights = history(Path('delivery-times.tsv'), system)
    assert set(weights) == set(all_cases)
    actual = [ids(f'{system}-{i}') for i in (1, 2)]
    assert sorted(actual[0] + actual[1]) == sorted(all_cases)
    assert actual == distribute(all_cases, 2, weights)
    def longest(groups):
        return max(sum(weights[name] for name in group) for group in groups)
    assert longest(actual) < longest(distribute(all_cases, 2, {}))

sample = Path('sample.tsv')
sample.write_text(''.join(f'Linux\tA\t{n}\n' for n in [1000, 100, 10, 20, 30, 40]) + 'macOS\tA\t12\n')
assert history(sample, 'Linux') == {'A': 30}
assert history(sample, 'macOS') == {'A': 12}
for invalid in ['NaN', '-1', 'inf', '0', '?']:
    sample.write_text(f'Linux\tA\t{invalid}\n')
    assert history(sample, 'Linux') == {}
sample.unlink()
assert not history(sample, 'Linux')
assert distribute(['A','B','C','D'], 2, {'A': 1}) == [['A','C'], ['B','D']]
assert distribute(['A','B','C','D'], 2, {'A': 10,'B': 2,'C': 1}) == [['A'], ['B','D','C']]
try:
    distribute(['A','B','A'], 2, {})
except ValueError:
    pass
else:
    raise AssertionError('se aceptó un caso duplicado')
PY
echo 'PASS: inventario de 133 casos, reparto reproducible Linux y macOS, mediana y fallback'

# Sustituir cada suite por un registro de ejecución, incluso esta misma.
mkdir general
cp "$source_dir"/{run.sh,shards.py,suite-times.tsv} general/
for suite in "$source_dir"/*-test.sh "$source_dir"/*-consistency.sh; do
  [ "${suite##*/}" != delivery-test.sh ] || continue
  printf 'echo "${0##*/}" >>"$SUITES"\n' >"general/${suite##*/}"
done
printf 'exit 1\n' >general/delivery-test.sh
SUITES="$tmp/all" bash general/run.sh rest >/dev/null
for system in Linux macOS; do
  for part in 1 2; do
    SUITES="$tmp/$system-$part.list" RUNNER_OS="$system" bash general/run.sh rest "$part/2" >/dev/null
  done
  diff <(sort all) <(sort "$system-1.list" "$system-2.list")
done
python3 -IB - <<'PY'
from pathlib import Path
import sys
sys.path.insert(0,'general')
from shards import history
data = history(Path('general/suite-times.tsv'), 'macOS')
original = Path('all').read_text().splitlines()
def duration(part):
    return sum(data.get(name,0) for name in part)
before = max(duration(original[i::2]) for i in range(2))
after = max(duration(Path(f'macOS-{i}.list').read_text().splitlines()) for i in (1,2))
assert 0 < after < before
print(f'PASS: suites sin duplicados, estimación máxima en macOS {before} s → {after} s')
PY
