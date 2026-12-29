import json


def cargar(ruta='tareas.json'):
    with open(ruta, encoding='utf8') as archivo:
        return json.load(archivo)
