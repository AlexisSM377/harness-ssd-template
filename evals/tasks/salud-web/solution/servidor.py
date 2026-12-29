import sys
from http.server import BaseHTTPRequestHandler, HTTPServer

import rutas


class Servidor(BaseHTTPRequestHandler):
    def do_GET(self):
        ruta = rutas.RUTAS.get(self.path)
        if not ruta:
            self.send_error(404)
            return
        codigo, tipo, cuerpo = ruta()
        datos = cuerpo.encode('utf8')
        self.send_response(codigo)
        self.send_header('Content-Type', tipo)
        self.send_header('Content-Length', str(len(datos)))
        self.end_headers()
        self.wfile.write(datos)


if __name__ == '__main__':
    HTTPServer(('127.0.0.1', int(sys.argv[1])), Servidor).serve_forever()
