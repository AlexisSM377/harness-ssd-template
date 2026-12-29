from formato import importe


def factura(pedido):
    return f"Factura {pedido['id']}: {importe(pedido['total'])}"
