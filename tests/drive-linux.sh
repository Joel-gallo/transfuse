#!/bin/bash
# Uses the app like a person would, in a virtual screen beside tests/server.py.
# Usage: drive-linux.sh APP PICTURES
set -eu
app=$1 out=$2 here=$(cd "$(dirname "$0")" && pwd)
export HOME; HOME=$(mktemp -d)
box=$HOME/Transfuse
openbox & wm=$!
sleep 2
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

pick "$here/collection.json" import
ls -1 "$box"
[ -f "$box/Users - Add.http" ] && [ -f "$box/Teapot.http" ] || fail 'importing'

pick "$here/bruno/opencollection.yml" bruno
click 680 215; sleep 1           # The Local environment
shot bruno-done
cat "$box/Ping.http" || fail 'importing from Bruno'
grep -q 'GET http://localhost:8765/ping' "$box/Ping.http" && grep -q 'Bearer abc' "$box/Ping.http" || fail 'filling in the environment'
pick "$here/bru/bruno.json" bru
[ -f "$box/Old ping.http" ] || fail 'importing .bru files'
pick "$here/postman-backup.zip" backup
click 680 215; sleep 1           # The Local environment
shot backup-done
[ -f "$box/Billing - Pay.http" ] && grep -q 'GET http://localhost:8765/users' "$box/Shop - Users - List.http" || fail 'importing a Postman backup'

click 700 66; key End; say '?changed=1'
xdotool key --clearmodifiers alt+F4; sleep 2
if kill -0 $pid 2>/dev/null; then fail 'closing'; fi
grep -q 'changed=1' "$box"/*.http || fail 'saving on close'
echo "RESULT everything worked"
