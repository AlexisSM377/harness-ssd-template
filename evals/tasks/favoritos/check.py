import sys
sys.path.insert(0, sys.argv[1])
import tempfile
from pathlib import Path
from favoritos import Favoritos

with tempfile.TemporaryDirectory() as folder:
    path = Path(folder)/'f.json'
    first = Favoritos(str(path))
    assert first.alternar('b') is True and first.alternar('a') is True and first.alternar('c') is True
    assert first.alternar('a') is False
    assert Favoritos(str(path)).lista() == ['b', 'c']
    for damaged in ('{roto', '{"a": 1}'):
        path.write_text(damaged)
        try:
            Favoritos(str(path)).alternar('x')
        except ValueError:
            assert path.read_text() == damaged
        else:
            raise AssertionError('aceptó un archivo dañado')
