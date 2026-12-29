import argparse

from tareas import cargar


def main():
    parser = argparse.ArgumentParser()
    ordenes = parser.add_subparsers(dest='orden_principal', required=True)
    listar = ordenes.add_parser('listar')
    listar.add_argument('--orden', choices=['prioridad'])
    opciones = parser.parse_args()
    tareas = cargar()
    if opciones.orden:
        tareas.sort(key=lambda tarea: tarea['prioridad'])
    for tarea in tareas:
        print(tarea['titulo'])


if __name__ == '__main__':
    main()
