#!/usr/bin/env bash
# Compila o nucleo do editor (Rust puro). Uso: nucleo_compilar.sh PASTA_DO_MOTOR_EDITOR SAIDA
# O motor-runtime tem de estar em PASTA_DO_MOTOR_EDITOR/motor-runtime. SAIDA/linux serve os testes; SAIDA/jniLibs vai no APK.
set -euo pipefail
E="$1"; S="$2"; M="$E/crates/editor-ffi/Cargo.toml"; T="$E/crates/editor-ffi/target"
export CARGO_PROFILE_RELEASE_STRIP=symbols CARGO_PROFILE_RELEASE_LTO=thin
cargo build --release --manifest-path "$M"
mkdir -p "$S/linux"; cp "$T/release/libeditor_ffi.so" "$S/linux/"
NDK="${ANDROID_NDK_LATEST_HOME:-${ANDROID_NDK_HOME:?falta o NDK}}/toolchains/llvm/prebuilt/linux-x86_64/bin"
while read -r abi alvo clang; do
  rustup target add "$alvo"
  V="$(echo "$alvo" | tr 'a-z-' 'A-Z_')"
  env "CARGO_TARGET_${V}_LINKER=$NDK/${clang}24-clang" RUSTFLAGS="-C link-arg=-Wl,-z,max-page-size=16384" \
    cargo build --release --manifest-path "$M" --lib --target "$alvo"
  mkdir -p "$S/jniLibs/$abi"; cp "$T/$alvo/release/libeditor_ffi.so" "$S/jniLibs/$abi/"
  "$NDK/llvm-nm" -D --defined-only "$S/jniLibs/$abi/libeditor_ffi.so" | grep -q ' ef_abi_versao'
done <<'L'
arm64-v8a aarch64-linux-android aarch64-linux-android
armeabi-v7a armv7-linux-androideabi armv7a-linux-androideabi
x86_64 x86_64-linux-android x86_64-linux-android
L
ls -la "$S"/*/* "$S"/jniLibs/*/*
