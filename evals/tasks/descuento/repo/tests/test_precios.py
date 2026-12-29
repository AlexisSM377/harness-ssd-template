import unittest

from decimal import Decimal

from precios import total


class Precios(unittest.TestCase):
    def test_total(self):
        self.assertEqual(total([('1.50', 2)]), Decimal('3.00'))
