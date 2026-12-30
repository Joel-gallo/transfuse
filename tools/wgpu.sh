#!/bin/sh
# Builds libwgpu_native.so for Linux with only what the app uses: Vulkan, and shaders in WGSL. Needs Docker.
# The one from github.com/gfx-rs/wgpu-native can do more and is 7.7 MB. This one has the same code.
# Usage: wgpu.sh FOLDER, where the library goes.
set -eu
mkdir -p "$1"
docker run --rm -v "$(realpath "$1"):/out" rust:1.93-bookworm@sha256:7c4ae649a84014c467d79319bbf17ce2632ae8b8be123ac2fb2ea5be46823f31 sh -ec '
  (apt-get update -q && apt-get install -yq --no-install-recommends libclang-dev clang) > /dev/null
  git init -q /wgpu && cd /wgpu
  git fetch -q --depth 1 https://github.com/gfx-rs/wgpu-native 6aed50955d934ac36049ba8d002034841633ae02 # v29.0.1.1
  git checkout -q FETCH_HEAD
  git submodule -q update --init --depth 1
  export CARGO_PROFILE_RELEASE_OPT_LEVEL=z CARGO_PROFILE_RELEASE_LTO=fat CARGO_PROFILE_RELEASE_CODEGEN_UNITS=1 \
    CARGO_PROFILE_RELEASE_PANIC=abort CARGO_PROFILE_RELEASE_STRIP=symbols
  cargo build -q --release --locked --no-default-features --features vulkan,wgsl
  cp target/release/libwgpu_native.so /out/'
