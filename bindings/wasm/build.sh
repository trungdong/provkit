#!/bin/sh
# Builds provkit.wasm beside this script and prints its size.
set -eu
cd "$(dirname "$0")"
cargo build --locked --profile wasm --target wasm32-unknown-unknown -p provkit-wasm
target=$(cargo metadata --format-version 1 --no-deps | sed 's/.*"target_directory":"\([^"]*\)".*/\1/')
cp "$target/wasm32-unknown-unknown/wasm/provkit_wasm.wasm" provkit.wasm
echo "provkit.wasm: $(wc -c <provkit.wasm) bytes, $(gzip -9c provkit.wasm | wc -c) with gzip"
