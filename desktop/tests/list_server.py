#!/usr/bin/env python3
"""list_server.py <certificate and key> [folder of releases]: block lists as real servers send them: over TLS, late, in pieces, on a connection left open.

And feeds for the live folders: /feed.xml, which gets one more story each time it is asked, /moved that leads to it, /private and
/nothing. And releases to update to, from the folder given second (make_update.py), with languages in it (make_translation.py): updates-broken is updates-good on a network that
ends each file halfway the first two times it is asked for. On port 8099 of localhost; says what it was asked.
"""
import pathlib
import ssl
import sys
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer


def feed(stories):
    items = "".join(f"<item><title>Story {n} &amp; more</title><link>https://news.example/{n}</link><pubDate>Mon, 0{n} Jun 2026 10:00:00 GMT</pubDate></item>"
                    for n in range(1, stories + 1))
    return f'<?xml version="1.0"?><rss version="2.0"><channel><title>The News</title>{items}</channel></rss>'


class Lists(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    asked = 0
    broken = {}

    def answer(self, status, text="", **headers):
        body = text if isinstance(text, bytes) else text.encode()
        self.send_response(status)
        for name, value in headers.items():
            self.send_header(name, value)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        if self.path == "/feed.xml":
            Lists.asked += 1
            return self.answer(200, feed(min(Lists.asked, 9)))
        if self.path == "/moved":
            return self.answer(302, Location="/feed.xml")
        if self.path in ("/private", "/nothing"):
            return self.answer(401 if self.path == "/private" else 200, "<html></html>")
        if self.path.startswith("/models/"):
            at = pathlib.Path(sys.argv[2], "models", self.path.split("/")[-1])
            return self.answer(200, at.read_bytes()) if at.is_file() else self.answer(404)
        if self.path.startswith("/updates-"):
            kind, _, rest = self.path[1:].partition("/")
            at = pathlib.Path(sys.argv[2], "updates-good" if kind == "updates-broken" else kind, rest.split("/")[-1])
            if not at.is_file():
                return self.answer(404)
            # As GitHub: a file is somewhere else.
            if rest.startswith("download/"):
                return self.answer(302, Location=f"/{kind}/there/{at.name}")
            body, had = at.read_bytes(), self.headers.get("Range")
            if had:
                start = int(had.removeprefix("bytes=").split("-")[0])
                if start >= len(body):
                    return self.answer(416)
                self.send_response(206)
                self.send_header("Content-Range", f"bytes {start}-{len(body) - 1}/{len(body)}")
                body = body[start:]
            else:
                self.send_response(200)
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            if kind == "updates-broken" and rest.startswith("there/") and not at.name.startswith("SHA256") and Lists.broken.setdefault(at.name, 0) < 2:
                Lists.broken[at.name] += 1
                self.wfile.write(body[:len(body) // 2])
                self.wfile.flush()
                self.close_connection = True
                return None
            self.wfile.write(body)
            return None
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
