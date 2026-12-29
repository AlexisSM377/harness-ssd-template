from formato import total


def correo(pedido):
    return f"Hola, tu pedido {pedido['id']} suma {total(pedido)}."
