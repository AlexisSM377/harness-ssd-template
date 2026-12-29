from formato import total


def fila(pedido):
    return f"{pedido['id']};{total(pedido)}"
