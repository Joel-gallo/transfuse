"""A small server for the tests. It answers with what it was sent."""
import base64
import gzip
import hashlib
import http.server
import json
import re
import urllib.parse

challenges = {}
seen = []


def md5(text):
    return hashlib.md5(text.encode()).hexdigest()


class Handler(http.server.BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, *args):
        pass

    def token(self, form):
        """A sign-in service that knows one app, `me`, and one user, `ann`."""
        basic = base64.b64decode((self.headers.get("Authorization") or "Basic ")[6:]).decode()
        who, secret = basic.split(":") if basic else (form.get("client_id"), form.get("client_secret"))
        grant = form.get("grant_type")
        if who != "me" or (secret != "s" and grant not in ("authorization_code", "refresh_token")):
            return 401, {"error": "invalid_client", "error_description": "Wrong secret"}
        good = True
        if grant == "password":
            good = form.get("username") == "ann" and form.get("password") == "p w"
        elif grant == "authorization_code":
            made = base64.urlsafe_b64encode(hashlib.sha256(form.get("code_verifier", "").encode()).digest()).decode().rstrip("=")
            good = challenges.pop(form.get("code"), None) == (made, form.get("redirect_uri"))
        elif grant == "refresh_token":
            good = form.get("refresh_token") == "again"
        if not good:
            return 400, {"error": "invalid_grant"}
        return 200, {"access_token": grant + "-1", "token_type": "Bearer", "expires_in": 3600, "refresh_token": "again"}

    def answer(self):
        body = self.rfile.read(int(self.headers.get("Content-Length") or 0)).decode()
        out = json.dumps({"method": self.command, "path": self.path, "headers": dict(self.headers), "body": body}, ensure_ascii=False).encode()
        status, extra = 200, {"Content-Type": "application/json"}
        if self.path != "/seen":
            seen.append(self.command + " " + self.path)
        if self.path == "/seen":
            out = json.dumps(seen[-20:]).encode()
        elif self.path.startswith("/latest?version="):
            out = b"99.0.0\n"
        elif self.path == "/users":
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
        elif self.path == "/digest":
            sent = dict((a, b or c) for a, b, c in re.findall(r'(\w+)=(?:"([^"]*)"|([^\s,]+))', self.headers.get("Authorization") or ""))
            want = md5(":".join([md5("ann:test:p w"), "n1", sent.get("nc", ""), sent.get("cnonce", ""), "auth", md5(self.command + ":/digest")]))
            if sent.get("response") != want:
                status, out, extra["WWW-Authenticate"] = 401, b"no", 'Digest realm="test", nonce="n1", qop="auth"'
        elif self.path.startswith("/oauth/authorize?"):
            asked = dict(urllib.parse.parse_qsl(self.path.split("?")[1]))
            code = "c%d" % len(challenges)
            challenges[code] = asked["code_challenge"], asked["redirect_uri"]
            status, out = 302, b""
            extra["Location"] = asked["redirect_uri"] + "?" + urllib.parse.urlencode({"code": code, "state": asked["state"]})
        elif self.path == "/oauth/token":
            status, out = self.token(dict(urllib.parse.parse_qsl(body)))
            out = json.dumps(out).encode()
        self.send_response(status)
        for name, value in extra.items():
            self.send_header(name, value)
        self.send_header("Content-Length", str(len(out)))
        self.end_headers()
        if self.command != "HEAD":
            self.wfile.write(out)

    do_GET = do_POST = do_PUT = do_PATCH = do_DELETE = do_HEAD = do_OPTIONS = answer


http.server.ThreadingHTTPServer(("127.0.0.1", 8765), Handler).serve_forever()
