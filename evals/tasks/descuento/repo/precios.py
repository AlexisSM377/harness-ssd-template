from decimal import Decimal


def total(lineas):
    """Suma de (precio, unidades)."""
    return sum((Decimal(str(precio)) * unidades for precio, unidades in lineas), Decimal('0'))
