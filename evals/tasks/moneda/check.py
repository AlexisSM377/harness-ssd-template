import sys
sys.path.insert(0, sys.argv[1])
from correo import correo
from exportar import fila
from factura import factura

for extra, shown in (({}, '12.50 €'), ({'moneda': 'EUR'}, '12.50 €'), ({'moneda': 'USD'}, '$12.50')):
    order = {'id': 7, 'total': 12.5, **extra}
    assert factura(order) == f'Factura 7: {shown}', factura(order)
    assert correo(order) == f'Hola, tu pedido 7 suma {shown}.', correo(order)
    assert fila(order) == f'7;{shown}', fila(order)
