def importe(valor, moneda='EUR'):
    if moneda == 'USD':
        return f'${valor:.2f}'
    if moneda == 'EUR':
        return f'{valor:.2f} €'
    raise ValueError(f'Moneda desconocida: {moneda}')


def total(pedido):
    return importe(pedido['total'], pedido.get('moneda', 'EUR'))
