import unittest

from tareas import cargar


class Tareas(unittest.TestCase):
    def test_carga(self):
        self.assertEqual(len(cargar()), 4)
