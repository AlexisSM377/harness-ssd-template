"""Reparto reproducible sin depender del orden de los trabajos de CI."""
from collections import defaultdict
from pathlib import Path
from statistics import median
import math
import sys


def history(path, platform):
    samples = defaultdict(list)
    try:
        for line in path.read_text(encoding='utf8').splitlines():
            if line.startswith('#') or not line:
                continue
            system, name, seconds = line.split('\t')
            if system == platform:
                value = float(seconds)
                if not math.isfinite(value) or value <= 0:
                    return {}
                samples[name].append(value)
    except (OSError, ValueError):
        return {}
    return {name: median(values[-5:]) for name, values in samples.items()}


def distribute(cases, total, weights):
    if not cases or len(set(cases)) != len(cases):
        raise ValueError('El inventario debe incluir cada caso una sola vez')
    if total == 1:
        return [cases]
    groups = [[] for _ in range(total)]
    known = [weights[name] for name in cases if name in weights]
    if not known or len(known)*2 < len(cases):
        return [cases[i::total] for i in range(total)]
    missing = median(known)
    loads = [0.0]*total
    for name in sorted(cases, key=lambda s: -weights.get(s, missing)):
        index = min(range(total), key=loads.__getitem__)
        groups[index].append(name)
        loads[index] += weights.get(name, missing)
    if sorted(case for group in groups for case in group) != sorted(cases):
        raise ValueError('El reparto perdió o duplicó un caso')
    return groups


if __name__ == '__main__':
    suites = sys.argv[1] == '--suites'
    if suites:
        platform, part = sys.argv[2:]
        root = Path(__file__).resolve().parent
        inventory = [p.name for pattern in ('*-test.sh', '*-consistency.sh')
                     for p in sorted(root.glob(pattern)) if p.name != 'delivery-test.sh' and p.is_file()]
    else:
        platform, part, *inventory = sys.argv[1:]
    number, count = map(int, part.split('/'))
    if not 1 <= number <= count <= 9:
        sys.exit('Parte inválida')
    table = 'suite-times.tsv' if suites else 'delivery-times.tsv'
    costs = history(Path(__file__).with_name(table), platform)
    selected = distribute(inventory, count, costs)[number-1]
    for case in selected:
        print(case)
