#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SOURCE="$ROOT/app/src/main/cpp/lse-emu/lse_emu.c"
OUTPUT="$ROOT/app/src/main/assets/lseemu/liblse_emu.so"
NDK_VERSION="29.0.14206865"
NDK_ROOT="${ANDROID_NDK_HOME:-${ANDROID_NDK_LATEST_HOME:-${ANDROID_HOME:-}/ndk/$NDK_VERSION}}"
CLANG="${ANDROID_NDK_CLANG:-$NDK_ROOT/toolchains/llvm/prebuilt/linux-x86_64/bin/aarch64-linux-android28-clang}"
READELF="${ANDROID_NDK_READELF:-$NDK_ROOT/toolchains/llvm/prebuilt/linux-x86_64/bin/llvm-readelf}"
OBJDUMP="${ANDROID_NDK_OBJDUMP:-$NDK_ROOT/toolchains/llvm/prebuilt/linux-x86_64/bin/llvm-objdump}"

if [[ ! -x "$CLANG" ]]; then
    echo "Android NDK clang not found: $CLANG" >&2
    echo "Install NDK $NDK_VERSION or set ANDROID_NDK_HOME." >&2
    exit 1
fi
if [[ ! -x "$READELF" ]]; then
    echo "Android NDK llvm-readelf not found: $READELF" >&2
    exit 1
fi
if [[ ! -x "$OBJDUMP" ]]; then
    echo "Android NDK llvm-objdump not found: $OBJDUMP" >&2
    exit 1
fi

mkdir -p "$(dirname "$OUTPUT")"
"$CLANG" -shared -fPIC -O2 -march=armv8-a -mno-outline-atomics \
    -Wall -Wextra -Wno-unused-parameter \
    -Wl,-z,now,-z,max-page-size=16384,-soname,liblse_emu.so \
    -o "$OUTPUT" "$SOURCE" -ldl

"$READELF" -h "$OUTPUT" | grep -E 'Machine:.*AArch64' >/dev/null
"$READELF" -d "$OUTPUT" | grep -E 'libc.so' >/dev/null
if "$READELF" -d "$OUTPUT" | grep -E 'libc.so.6' >/dev/null; then
    echo "Invalid glibc dependency: expected Android Bionic ABI" >&2
    exit 1
fi
if "$OBJDUMP" -d "$OUTPUT" | grep -Ei '^[[:space:]]*[[:xdigit:]]+:[[:space:]]+[[:xdigit:][:space:]]+[[:space:]]+(ldadd|ldclr|ldeor|ldset|ldsmax|ldsmin|ldumax|ldumin|stadd|stclr|steor|stset|cas|casp|swp|ldapr)[a-z]{0,3}[[:space:]]' >/dev/null; then
    echo "ARMv8.1 LSE opcode found in ARMv8.0 compatibility library" >&2
    exit 1
fi
echo "Built Android Bionic ARMv8.0 LSE emulator: $OUTPUT"
