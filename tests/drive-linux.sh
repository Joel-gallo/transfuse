#!/bin/bash
# Uses the app like a person would, in a virtual screen beside tests/server.py.
# Usage: drive-linux.sh APP PICTURES
set -eu
app=$1 out=$2 here=$(cd "$(dirname "$0")" && pwd)
export HOME; HOME=$(mktemp -d)
box=$HOME/Transfuse
openbox & wm=$!
sleep 2
# Stands in for the browser. The app looks for `xdg-open` by name.
mkdir "$HOME/bin"; printf '#!/bin/sh\nexec curl -sL -o "$HOME/page.html" "$1"\n' > "$HOME/bin/xdg-open"; chmod +x "$HOME/bin/xdg-open"
export PATH="$HOME/bin:$PATH"
"$app" & pid=$!
trap 'kill $wm $pid 2>/dev/null || true' EXIT
sleep 5
win=$(xdotool search --onlyvisible --name '^Transfuse$' | head -1)
xdotool windowactivate --sync "$win"

shot() { import -window root "$out-$1.png"; }
click() { xdotool mousemove --window "$win" "$1" "$2"; sleep .2; xdotool click 1; sleep .4; }
key() { xdotool key --clearmodifiers "$1"; sleep .4; }
say() { xdotool type --delay 25 "$1"; sleep .3; }
# What the reply pane holds, by way of the clipboard.
reply() { click 900 400; key ctrl+a; key ctrl+c; timeout 5 xclip -o -selection clipboard; }
memory() { awk '/^Pss:/{print $2}' "/proc/$pid/smaps_rollup"; }
# Imports a file through the system's dialog. $2 names the pictures.
pick() {
    click 196 28; sleep 3
    shot "$2-dialog"
    dialog=$(xdotool search --onlyvisible --name 'Import a Postman' | head -1) || fail 'opening the file dialog'
    xdotool windowactivate --sync "$dialog"
    # Pasted, because the dialog completes what is typed.
    printf %s "$1" | xclip -selection clipboard
    key ctrl+l; key ctrl+a; key ctrl+v; sleep 1
    # The first press can only accept the path. The next one closes the dialog.
    for how in Return Return ok ok; do
        xdotool search --onlyvisible --name 'Import a Postman' >/dev/null || break
        if [ $how = ok ]; then
            eval "$(xdotool getwindowgeometry --shell "$dialog" | grep -E '^(X|Y|WIDTH|HEIGHT)=')"
            echo "dialog at $X,$Y size $WIDTH,$HEIGHT"
            xdotool mousemove $((X + WIDTH - 40)) $((Y + HEIGHT - 34)); sleep .3; xdotool click 1
        else
            key $how
        fi
        sleep 1.5
    done
    sleep 1
    xdotool windowactivate --sync "$win"
    shot "$2"
}
fail() { shot failed; echo "FAILED: $1"; exit 1; }

echo "RESULT memory idle: $(memory) KB"
say 'localhost:8765/users'; key Return; sleep 2
shot reply
echo "RESULT memory with a reply: $(memory) KB"
reply | grep -q 'Ada Lovelace' || fail 'copying a reply'

click 90 28                      # New request
click 700 66; say 'localhost:8765/x'
click 300 66; xdotool mousemove --window "$win" 300 134; sleep .5
shot menu                        # POST is lit under the mouse
key Down; shot menu-keys; key Return   # and the arrow keys pick it
click 335 116                    # Body
printf '{"pasted": "日本語 é", "n": 1}' | xclip -selection clipboard
click 400 300; key ctrl+v; say ' '
key ctrl+Return; sleep 2
shot post
got=$(reply)
echo "$got" | grep -q '"method": "POST"' || fail 'picking POST'
echo "$got" | grep -q '日本語 é' || fail 'pasting a body'

click 90 28                      # A request that signs in through the browser
click 700 66; say 'localhost:8765/mine'
click 270 116                    # Headers
printf 'Authorization: OAuth2 grant=authorization_code token_url=http://localhost:8765/oauth/token auth_url=http://localhost:8765/oauth/authorize client_id=me' | xclip -selection clipboard
click 400 300; key ctrl+v
click 395 116; shot auth         # Auth
click 700 66; key Return; sleep 4
shot signed-in
reply | grep -q 'Bearer authorization_code-1' || fail 'signing in through the browser'
grep -q 'You can close this tab' "$HOME/page.html" || fail 'answering the browser'
[ "$(stat -c %a "$box/.tokens")" = 600 ] || fail 'keeping the token private'

pick "$here/collection.json" import
ls -1 "$box"
[ -f "$box/Shop/Users/Add.http" ] && [ -f "$box/Shop/Teapot.http" ] || fail 'importing'

pick "$here/bruno/opencollection.yml" bruno
grep -q 'GET {{host}}/ping' "$box/Ward/Ping.http" && grep -q 'token=abc' "$box/Local.env" || fail 'importing from Bruno'
click 100 222; click 700 66; key Return; sleep 2   # Ping, in the Ward folder
shot bruno-sent
got=$(reply)
echo "$got" | grep -q '/ping' && echo "$got" | grep -q 'Bearer abc' || fail 'filling in the environment'
click 1090 26; shot envs; click 1090 121; sleep .5   # The Prod environment
[ "$(cat "$box/.environment")" = Prod ] || fail 'switching the environment'
click 455 116; shot variables
click 1090 26; click 1090 91; sleep .5               # and Local again
pick "$here/bru/bruno.json" bru
[ -f "$box/Old/Old ping.http" ] || fail 'importing .bru files'
pick "$here/postman-backup.zip" backup
[ -f "$box/Billing/Pay.http" ] && grep -q 'GET {{host}}/users' "$box/Shop 2/Users/List.http" || fail 'importing a Postman backup'

click 700 66; key End; say '?changed=1'
xdotool key --clearmodifiers alt+F4; sleep 2
if kill -0 $pid 2>/dev/null; then fail 'closing'; fi
grep -rq 'changed=1' "$box" || fail 'saving on close'
echo "RESULT everything worked"
