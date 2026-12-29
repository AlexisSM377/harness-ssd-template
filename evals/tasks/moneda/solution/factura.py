from formato import total


def factura(pedido):
    return f"Factura {pedido['id']}: {total(pedido)}"
