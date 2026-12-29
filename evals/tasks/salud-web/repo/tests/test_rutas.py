import unittest

from rutas import RUTAS


class Rutas(unittest.TestCase):
    def test_inicio(self):
        self.assertEqual(RUTAS['/']()[2], 'Hola')
