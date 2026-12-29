import json
import os


class Favoritos:
    def __init__(self, ruta):
        self.ruta = ruta
        self._ids = []
        if os.path.exists(ruta):
            with open(ruta, encoding='utf8') as archivo:
                datos = json.load(archivo)
            if not isinstance(datos, list):
                raise ValueError('Archivo de favoritos dañado')
            self._ids = datos

    def lista(self):
        return list(self._ids)

    def alternar(self, id):
        marcado = id not in self._ids
        nuevos = [*self._ids, id] if marcado else [i for i in self._ids if i != id]
        temporal = f'{self.ruta}.tmp'
        with open(temporal, 'w', encoding='utf8') as archivo:
            json.dump(nuevos, archivo)
        os.replace(temporal, self.ruta)
        self._ids = nuevos
        return marcado
