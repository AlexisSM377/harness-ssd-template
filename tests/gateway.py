"""OmniRoute simulado: pide clave, escucha solo en 127.0.0.1 y escribe su puerto."""
import http.server
import os
import sys


class Gateway(http.server.BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def do_GET(self):
        self.send_response(401)
        self.send_header('Content-Length', '0')
        self.end_headers()


server = http.server.HTTPServer(('127.0.0.1', 0), Gateway)
with open(sys.argv[1]+'.tmp', 'w') as file:
    file.write(str(server.server_address[1]))
os.rename(sys.argv[1]+'.tmp', sys.argv[1])
server.serve_forever()
