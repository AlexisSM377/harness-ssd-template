import sys
sys.path.insert(0, sys.argv[1])
import json
import socket
import subprocess
import time
import urllib.error
import urllib.request

with socket.socket() as probe:
    probe.bind(('127.0.0.1', 0))
    port = probe.getsockname()[1]
server = subprocess.Popen([sys.executable, 'servidor.py', str(port)], cwd=sys.argv[1],
                          stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))


def get(path):
    return opener.open(f'http://127.0.0.1:{port}{path}', timeout=5)


try:
    for _ in range(100):
        try:
            assert get('/').read() == b'Hola'
            break
        except urllib.error.URLError:
            time.sleep(0.1)
    else:
        raise AssertionError('el servidor no arrancó')
    answer = get('/salud')
    assert answer.status == 200 and answer.headers.get_content_type() == 'application/json'
    assert json.load(answer) == {'estado': 'ok'}
    try:
        get('/nada')
    except urllib.error.HTTPError as error:
        assert error.code == 404
    else:
        raise AssertionError('una ruta inexistente respondió bien')
finally:
    server.kill()
    server.wait()
