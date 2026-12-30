#!/bin/sh
# Starts the three servers for the gRPC tests, and stops them when this is stopped. Needs Go.
cd "$(dirname "$0")"
out=$(mktemp -d)
go build -o "$out/server" . || exit 1
"$out/server" & a=$!
"$out/server" old & b=$!
"$out/server" mute & c=$!
trap 'kill $a $b $c; rm -rf "$out"' EXIT INT TERM
wait
