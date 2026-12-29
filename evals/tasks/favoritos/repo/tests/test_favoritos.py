import unittest

from favoritos import Favoritos


class Inicio(unittest.TestCase):
    def test_vacio(self):
        self.assertEqual(Favoritos('no-existe.json').lista(), [])
