sed -n "/<<'C'/,/^C$/p" tests/drive-mac.sh | sed '1d;$d' > hand.c; cc hand.c -o hand -framework ApplicationServices; mkdir -p build
T='of type {"public.json", "public.yaml", "public.zip-archive"}'
f=$PWD/tests/collection.json
try() { # name, script, mouse or keys
  osascript -e "$2" > out.txt 2> err.txt & p=$!
  sleep 5; w=$(./hand window $p || echo none); echo "$1: window $w"; screencapture -x "build/$1-a.png"
  if [ "$w" != none ]; then set -- "$1" "$2" "$3" $w; else set -- "$1" "$2" "$3" 520 146 880 448; fi
  if [ "$3" = mouse ]; then ./hand click $(($4 + $6 - 147)) $(($5 + $7 - 31)); sleep 2
  else ./hand click $(($4 + $6 / 2 + 100)) $(($5 + $7 / 2)); sleep 1; ./hand key 5 cmd shift; sleep 2; ./hand type "$f"; sleep 2; screencapture -x "build/$1-b.png"; ./hand key 36; sleep 2; ./hand key 36; sleep 2; fi
  screencapture -x "build/$1-c.png"
  if kill -0 $p 2>/dev/null; then echo "$1: still open"; kill $p; else echo "$1: closed, said: $(cat out.txt err.txt)"; fi
  sleep 1
}
try plain-mouse "choose file with prompt \"p\" $T" mouse
try plain-keys "choose file with prompt \"p\" $T" keys
try active-mouse "activate
choose file with prompt \"p\" $T" mouse
try active-keys "activate
choose file with prompt \"p\" $T" keys
