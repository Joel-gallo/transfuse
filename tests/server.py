"""A small server for the tests. It answers with what it was sent."""
import gzip
import http.server
import json
import socket


class Handler(http.server.BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, *args):
        pass

    def answer(self):
        body = self.rfile.read(int(self.headers.get("Content-Length") or 0)).decode()
        out = json.dumps({"method": self.command, "path": self.path, "headers": dict(self.headers), "body": body}, ensure_ascii=False).encode()
        status, extra = 200, {"Content-Type": "application/json"}
        if self.path == "/users":
            out = b'{"users":[{"id":1,"name":"Ada Lovelace","langs":["\xe6\x97\xa5\xe6\x9c\xac\xe8\xaa\x9e","\xc3\xa9"],"admin":true},{"id":2,"name":"Alan Turing","admin":false}],"page":1,"next":null}'
        elif self.path == "/moved":
            status, out, extra["Location"] = 302, b"", "/after"
        elif self.path == "/gzip":
            out, extra["Content-Encoding"] = gzip.compress(out), "gzip"
        elif self.path == "/binary":
            out, extra["Content-Type"] = bytes(range(256)), "image/png"
        elif self.path == "/big":
            out = b"[" + b'"0123456789",' * 300_000 + b"0]"
        elif self.path == "/teapot":
            status = 418
        self.send_response(status)
        for name, value in extra.items():
            self.send_header(name, value)
        self.send_header("Content-Length", str(len(out)))
        self.end_headers()
        if self.command != "HEAD":
            self.wfile.write(out)

    do_GET = do_POST = do_PUT = do_PATCH = do_DELETE = do_HEAD = do_OPTIONS = answer


# Looking up this name takes long on some Macs, and makes them ask about the local network.
socket.getfqdn = lambda name="": name
http.server.ThreadingHTTPServer(("127.0.0.1", 8765), Handler).serve_forever()
