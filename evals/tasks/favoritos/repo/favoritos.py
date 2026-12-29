class Favoritos:
    def __init__(self, ruta):
        self.ruta = ruta
        self._ids = []

    def lista(self):
        return list(self._ids)
