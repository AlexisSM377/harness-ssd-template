import sys
sys.path.insert(0, sys.argv[1])
from decimal import Decimal
from precios import con_descuento, total

assert total([('1.50', 2)]) == Decimal('3.00')
for args, expected in ((('100', 10), '90.00'), (('0.05', 50), '0.03'), (('0.25', 50), '0.13'),
                       (('10', 0), '10.00'), (('10', 100), '0.00')):
    got = con_descuento(Decimal(args[0]), args[1])
    assert isinstance(got, Decimal) and str(got) == expected, (args, got)
for bad in (-1, 101):
    try:
        con_descuento(Decimal('10'), bad)
    except ValueError:
        continue
    raise AssertionError(bad)
