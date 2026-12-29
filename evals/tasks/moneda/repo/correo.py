from formato import importe


def correo(pedido):
    return f"Hola, tu pedido {pedido['id']} suma {importe(pedido['total'])}."
