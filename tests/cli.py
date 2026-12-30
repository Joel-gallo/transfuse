"""Uses the app from a terminal, beside tests/server.py. Usage: cli.py APP"""
import os
import subprocess
import sys
import tempfile

home = tempfile.mkdtemp()
box = os.path.join(home, "Transfuse")
other = os.path.join(home, "repo", "api")
env = dict(os.environ, HOME=home, USERPROFILE=home)
# It has to work without a screen.
for name in ["DISPLAY", "WAYLAND_DISPLAY"]:
    env.pop(name, None)


def put(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", newline="", encoding="utf-8") as f:
        f.write(text)


def run(*words, cwd=home):
    p = subprocess.run([os.path.abspath(sys.argv[1]), *words], stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.PIPE, env=env, cwd=cwd, timeout=60)
    return p.returncode, p.stdout.decode(), p.stderr.decode()


put(box + "/Local.env", "host=localhost:8765\napi_token=s3cret\n")
put(box + "/Bad.env", "host=localhost:1\n")
put(box + "/.environment", "Local\n")
put(box + "/Shop/1 Sign in.http", "GET {{host}}/users\n# @set who = users[1].name\n\n")
put(box + "/Shop/2 é.http", "GET {{host}}/x?who={{who}}\nX-T: {{api_token}}\n\n")
put(box + "/Shop.http", "GET {{host}}/teapot\n\n")
put(box + "/Odd/Host.http", "GET {{api_token}}.invalid/\n\n")
put(box + "/Odd/In.http", "GET {{host}}/users\n# @set no = data.token\n\n")
put(box + "/Odd/Name.http", "GET {{nope}}/\n\n")
put(box + "/Odd/Oauth.http", "GET {{host}}/x\nAuthorization: OAuth2 grant=authorization_code token_url=localhost:8765/oauth/token auth_url=http://localhost:8765/oauth/authorize client_id=me\n\n")
put(box + "/Checks/Bad.http", "GET {{host}}/users\n# @check users[0].name is Bob\n# @check header Content-Type contains {{api_token}}\n\n")
put(box + "/Checks/Good.http", "GET {{host}}/teapot\n# @check status is 418\n# @check headers.Host is {{host}}\n\n")
put(box + "/Checks/Stream.http", "GET {{host}}/events\n# @check body contains [DONE]\n\n")
put(box + "/Rows/Get.http", "GET {{host}}/{{path}}\n\n")

for words in [["--help"], ["-h"], ["run", "Shop", "--help"]]:
    code, out, err = run(*words)
    assert code == 0 and "transfuse run NAME" in out and not err, (words, out, err)
for words in [["rnu"], ["run"], ["run", "Nope"], ["run", "Shop", "Rows"], ["run", "Shop", "--nope"], ["run", "Shop", "--env"], ["run", "Shop", "--env", "Nope"],
              ["run", "Shop", "--data", "nope.csv"], ["run", "Shop", "--dir", "nope"]]:
    code, out, err = run(*words)
    assert code == 2 and not out and "transfuse --help" in err, (words, code, out, err)

code, out, err = run("run", "shop/")
lines = out.splitlines()
assert code == 0 and not err and len(lines) == 3, out + err
assert lines[0].startswith("ok    200  GET  Shop/1 Sign in  ") and lines[1].startswith("ok    200  GET  Shop/2 é  ") and lines[2] == "2 requests, 0 failed. Environment: Local", out
code, out, err = run("run", "Shop")
assert code == 1 and out.startswith("FAIL  418  GET  Shop  ") and "1 request, 1 failed" in out, out
code, out, err = run("run", "Shop/", "--env=bad")
assert code == 1 and out.count("FAIL  ---") == 2 and "{{who}} has no value" in out and "Environment: Bad" in out, out
code, out, err = run("run", "Odd")
assert code == 1 and out.count("FAIL") == 4 and "s3cret" not in out + err and "(hidden)" in out, out
assert "FAIL  200  GET  Odd/In" in out and "{{no}} wasn't saved" in out and "{{nope}} has no value" in out and "needs a sign-in in the browser" in out, out

code, out, err = run("run", "Checks")
lines = out.splitlines()
assert code == 1 and lines[0].startswith("FAIL  200  GET  Checks/Bad") and "Check failed: users[0].name is Bob. It is Ada Lovelace." in out and "s3cret" not in out, out
assert lines[1].startswith("ok    418  GET  Checks/Good") and lines[1].endswith("  2 checks passed") and lines[2].startswith("ok    200") and lines[2].endswith("  1 check passed"), out

put(home + "/d.csv", '\ufeffpath\r\nusers\r\nteapot\r\n"a,b"\r\n')
code, out, err = run("run", "Rows", "--data", "d.csv")
lines = out.splitlines()
assert code == 1 and lines[0].startswith("ok    row 1  200  GET  Rows/Get") and lines[1].startswith("FAIL  row 2  418") and lines[2].startswith("ok    row 3  200"), out
assert lines[3] == "3 requests for 3 rows, 1 failed. Environment: Local", out

# A folder that came with a Git repository, without ~/Transfuse.
put(other + "/In/Get.http", "GET http://localhost:8765/users\n\n")
code, out, err = run("run", "In", "--dir", "api", cwd=home + "/repo")
assert code == 0 and "1 request, 0 failed. No environment was used." in out, out + err
assert os.listdir(other) == ["In"]
# It neither looks for updates nor keeps anything.
assert not [f for f in os.listdir(box) if f in (".updates", ".sent", ".history", ".tokens")]
print("RESULT cli worked", flush=True)
