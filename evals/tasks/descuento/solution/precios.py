from decimal import ROUND_HALF_UP, Decimal


def total(lineas):
    """Suma de (precio, unidades)."""
    return sum((Decimal(str(precio)) * unidades for precio, unidades in lineas), Decimal('0'))


def con_descuento(total, porcentaje):
    porcentaje = Decimal(str(porcentaje))
    if not 0 <= porcentaje <= 100:
        raise ValueError('El porcentaje debe estar entre 0 y 100')
    return (Decimal(str(total)) * (100 - porcentaje) / 100).quantize(Decimal('0.01'), ROUND_HALF_UP)
