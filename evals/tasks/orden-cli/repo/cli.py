import argparse

from tareas import cargar


def main():
    parser = argparse.ArgumentParser()
    ordenes = parser.add_subparsers(dest='orden_principal', required=True)
    ordenes.add_parser('listar')
    parser.parse_args()
    for tarea in cargar():
        print(tarea['titulo'])


if __name__ == '__main__':
    main()
