import json


def inicio():
    return 200, 'text/plain; charset=utf-8', 'Hola'


def salud():
    return 200, 'application/json', json.dumps({'estado': 'ok'})


RUTAS = {'/': inicio, '/salud': salud}
