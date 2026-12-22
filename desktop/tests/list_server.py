#!/usr/bin/env python3
"""list_server.py <certificate and key>: block lists as real servers send them: over TLS, late, in pieces, on a connection left open.

On port 8099 of localhost; says what it was asked.
"""
import ssl
import sys
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer


class Lists(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def do_GET(self):
        body = f"||fetched{self.path.strip('/')}.example^\n".encode() * 4000
        self.send_response(200)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        for at in range(0, len(body), 16384):
            time.sleep(0.02)
            self.wfile.write(body[at:at + 16384])
            self.wfile.flush()


sys.stderr.reconfigure(line_buffering=True)
server = ThreadingHTTPServer(("127.0.0.1", 8099), Lists)
context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
context.load_cert_chain(sys.argv[1])
server.socket = context.wrap_socket(server.socket, server_side=True)
server.serve_forever()
