import unittest

from factura import factura


class Factura(unittest.TestCase):
    def test_euros(self):
        self.assertEqual(factura({'id': 1, 'total': 12.5}), 'Factura 1: 12.50 €')
