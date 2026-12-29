#!/bin/bash
# Measures Postman on this machine: its size, and its memory on the first screen.
set -eu
cd "$(mktemp -d)"
curl -fsSL https://dl.pstmn.io/download/latest/linux_64 -o postman.tar.gz
tar xzf postman.tar.gz
echo "RESULT Postman download: $(stat -c %s postman.tar.gz) bytes, installed: $(du -sk Postman | cut -f1) KB"
echo "RESULT Postman version: $(grep -om1 '"version": *"[0-9.]*"' Postman/app/resources/app/package.json 2>/dev/null || echo unknown)"
export HOME=$PWD/home; mkdir home
openbox & 
./Postman/app/Postman --no-sandbox >/dev/null 2>&1 &
sleep 45
import -window root "$1-postman.png"
total=0 count=0
for pid in $(pgrep -f "$PWD/Postman/app|/Postman/app/"); do
    kb=$(awk '/^Pss:/{print $2}' "/proc/$pid/smaps_rollup" 2>/dev/null || true)
    if [ -n "$kb" ]; then total=$((total + kb)); count=$((count + 1)); fi
done
echo "RESULT Postman memory idle: $total KB in $count processes"
pkill -f /Postman/app/ || true
