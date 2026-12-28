"""Cierre de consumidores para pruebas parciales y entradas de recibos."""
import hashlib
import json
import os
from pathlib import Path
import re
import shlex
import shutil
import subprocess
import sys


def require(value):
    if not value:
        raise ValueError


def relative(name):
    require(isinstance(name, str) and name and not name.startswith(('/', '-')))
    require(not any(ord(c) < 32 for c in name) and not {'', '.', '..'}.intersection(name.split('/')))
    path = Path(name)
    require(path.absolute() == path.resolve())
    return path


def unique(pairs):
    data = dict(pairs)
    require(len(data) == len(pairs))
    return data


def node_id(value):
    # Python equipara True y 1, que son valores diferentes en JSON.
    require(type(value) is int or (isinstance(value, str) and value.strip()))
    return value


def graph_consumers(base, changed):
    # El grafo puede ampliar el mapa explícito, jamás quitarle casos.
    path = Path(os.environ.get('GRAPHIFY_OUT') or 'graphify-out')/'graph.json'
    try:
        metadata = path.lstat()
    except FileNotFoundError:
        return set()
    require(not path.is_symlink() and path.is_file() and metadata.st_size < 32*1024*1024)
    graph = json.loads(path.read_bytes(), object_pairs_hook=unique)
    require(isinstance(graph, dict))
    revision = graph.get('built_at_commit')
    require(isinstance(revision, str) and re.fullmatch('[a-f0-9]{7,64}', revision))
    current = subprocess.check_output(['git','rev-parse','--verify','HEAD^{commit}'], text=True).strip()
    matches = subprocess.check_output(['git','rev-parse','--disambiguate='+revision], text=True).splitlines()
    require(len(matches) == 1 and matches[0] in (base, current))
    require(isinstance(graph['nodes'], list) and graph['nodes'])
    require(('links' in graph) != ('edges' in graph))
    directed = graph.get('directed', True)
    require(isinstance(directed, bool))
    edges = graph['links'] if 'links' in graph else graph['edges']
    require(isinstance(edges, list))
    sources, files = {}, set()
    for node in graph['nodes']:
        require(isinstance(node, dict))
        key = node_id(node['id'])
        require(key not in sources)
        source = node['source_file']
        if source not in files:
            require(relative(source).is_file())
            files.add(source)
        sources[key] = source
    require(files.issuperset(changed))
    reverse = {}
    for edge in edges:
        require(isinstance(edge, dict))
        consumer = sources[node_id(edge['source'])]
        origin = sources[node_id(edge['target'])]
        if consumer != origin:
            reverse.setdefault(origin, set()).add(consumer)
            if not directed:
                reverse.setdefault(consumer, set()).add(origin)
    seen, todo = set(changed), list(changed)
    while todo:
        for other in reverse.get(todo.pop(), ()):
            if other not in seen:
                seen.add(other)
                todo.append(other)
    return seen.difference(changed)


def modules(base):
    file = relative('docs/test-modules.json')
    require(file.is_file() and file.stat().st_size < 1024*1024)
    data = json.loads(file.read_bytes(), object_pairs_hook=unique)
    require(isinstance(data, dict) and data)
    reverse, tests, roots = {}, {}, {}
    for name, item in data.items():
        require(re.fullmatch('[a-zA-Z0-9_.-]+', name))
        require(isinstance(item, dict) and set(item) == {'paths','tests','depends_on'})
        for group in item.values():
            require(isinstance(group, list) and all(isinstance(x,str) and x for x in group))
        require(item['paths'] and item['tests'])
        for directory in item['paths']:
            directory = directory.rstrip('/')
            require(relative(directory).is_dir() and directory not in roots)
            roots[directory] = name
        tests[name] = set(item['tests'])
        for test in tests[name]:
            require(relative(test).is_file())
        for dependency in item['depends_on']:
            require(dependency in data)
            reverse.setdefault(dependency, set()).add(name)
    changed = sys.stdin.buffer.read().decode().split('\0')
    require(changed.pop() == '' and changed)
    affected = set()
    for file in set(changed) | graph_consumers(base, changed):
        require(relative(file).is_file())
        owners = {name for directory,name in roots.items() if file.startswith(directory+'/')}
        owners.update(name for name,cases in tests.items() if file in cases)
        require(owners)
        affected.update(owners)
    todo = list(affected)
    while todo:
        for consumer in reverse.get(todo.pop(), ()):
            if consumer not in affected:
                affected.add(consumer)
                todo.append(consumer)
    for test in sorted(set().union(*(tests[name] for name in affected))):
        print(test)


def fingerprint(command):
    # Sin ejecutar herramientas ni imprimir el contenido de las entradas.
    files = [relative(name) for name in os.environ.get('RECEIPT_FILES', '').splitlines() if name]
    tools = os.environ.get('RECEIPT_TOOLS', '').split()
    words = shlex.split(command)
    if words and re.fullmatch(r'[\w./+-]+',words[0]) and shutil.which(words[0]):
        tools.append(words[0])
    digest = hashlib.sha256()
    for name in sorted(set(tools)):
        actual = shutil.which(name)
        require(actual)
        path = Path(actual).resolve()
        require(path.is_file())
        stat = path.stat()
        digest.update(repr((name,str(path),stat.st_dev,stat.st_ino,stat.st_size,
                            stat.st_mtime_ns,stat.st_ctime_ns)).encode())
    for path in files:
        require(path.is_file() and path.stat().st_size <= 16*1024*1024)
        digest.update(os.fsencode(path)+b'\x00'+hashlib.sha256(path.read_bytes()).digest())
    print(digest.hexdigest())


if __name__ == '__main__':
    try:
        if sys.argv[1] == 'modules':
            modules(sys.argv[2])
        elif sys.argv[1] == 'fingerprint':
            fingerprint(sys.argv[2])
        else:
            sys.exit(2)
    except (OSError, KeyError, AttributeError, ValueError, TypeError, RecursionError, subprocess.CalledProcessError):
        sys.exit(1)
