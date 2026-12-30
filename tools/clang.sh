#!/bin/sh
# Clang for a small app. tools/bundle.sh and the Linux build put it beside the real clang, and Blood runs it.
# Blood builds the C code of its window for speed. This builds it for size, and links with LLVM's
# linker, which can shrink the whole app at once and merge equal functions.
here=$(dirname "$0")
link=1
n=$#
while [ "$n" -gt 0 ]; do
  a=$1
  shift
  n=$((n - 1))
  case "$a" in
    -O3) a=-Oz ;;
    -c | -E | -S | -fsyntax-only | --version | -print*) link= ;;
  esac
  set -- "$@" "$a"
done
if [ -n "$link" ]; then
  set -- "$@" -fuse-ld=lld -Wl,--icf=safe
fi
exec "$here/clang" "$@"
