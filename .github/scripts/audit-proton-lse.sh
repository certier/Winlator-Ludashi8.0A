#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
WORK="${RUNNER_TEMP:-/tmp}/proton-lse-audit"
ARCHIVE="$WORK/proton-wine-11.0-7-arm64ec.wcp"
URL="https://github.com/stevenmx2/winlator-imagefs-v2/releases/download/pnew2/proton-wine-11.0-7-arm64ec.wcp"
SHA256="1ef0bb9efceb2278933b3fa2bfd374999b0d9a7c74045b67b9af8a9b5260f734"
OBJDUMP="${AARCH64_LINUX_GNU_OBJDUMP:-aarch64-linux-gnu-objdump}"
READELF="${AARCH64_LINUX_GNU_READELF:-aarch64-linux-gnu-readelf}"

rm -rf "$WORK"
mkdir -p "$WORK"
curl --fail --location --retry 4 --retry-delay 3 "$URL" -o "$ARCHIVE"
echo "$SHA256  $ARCHIVE" | sha256sum --check -

# WCP releases have been published with both Zstandard and XZ compression.
if zstd -q -t "$ARCHIVE" >/dev/null 2>&1; then
    tar --zstd -tf "$ARCHIVE" > "$WORK/archive-files.txt"
    TAR_DECOMPRESS=(--zstd)
elif xz -t "$ARCHIVE" >/dev/null 2>&1; then
    tar -Jtf "$ARCHIVE" > "$WORK/archive-files.txt"
    TAR_DECOMPRESS=(-J)
else
    echo "Unsupported Proton archive compression; expected Zstandard or XZ" >&2
    exit 1
fi
# Extract the complete WCP. Some tar implementations normalize leading
# "./" components while processing -T lists, which makes valid members fail
# with "Not found in archive". Extracting all members also handles WCPs whose
# payload is stored beneath a top-level directory.
tar "${TAR_DECOMPRESS[@]}" -xf "$ARCHIVE" -C "$WORK"

# Inspect every extracted package file; readelf below filters to AArch64 ELF
# objects. This covers root-level and prefixed WCP layouts.
: > "$WORK/all-files.txt"
find "$WORK" -type f ! -name '*.wcp' ! -name '*.dis' -print > "$WORK/all-files.txt"
for runtime in fexcore box64 wowbox64; do
    case "$runtime" in
        fexcore) runtime_archive="$ROOT/app/src/main/assets/fexcore/fexcore-2611.tzst" ;;
        box64) runtime_archive="$ROOT/app/src/main/assets/box64/box64-0.4.5.tzst" ;;
        wowbox64) runtime_archive="$ROOT/app/src/main/assets/wowbox64/wowbox64-0.4.2.tzst" ;;
    esac
    runtime_dir="$WORK/$runtime"
    mkdir -p "$runtime_dir"
    tar --zstd -xf "$runtime_archive" -C "$runtime_dir"
    find "$runtime_dir" -type f -print >> "$WORK/all-files.txt"
done

pattern='^[[:space:]]*[[:xdigit:]]+:[[:space:]]+[[:xdigit:][:space:]]+[[:space:]]+(ldadd|ldclr|ldeor|ldset|ldsmax|ldsmin|ldumax|ldumin|stadd|stclr|steor|stset|cas|casp|swp|ldapr)[a-z]{0,3}[[:space:]]'
unsupported_pattern='^[[:space:]]*[[:xdigit:]]+:[[:space:]]+[[:xdigit:][:space:]]+[[:space:]]+(sqrdmlah|sqrdmlsh|ldlar|stllr|ldapur|stlur|sdot|udot|usdot|sudot|ptrue|whilelo|whilelt|cntp|smstart|smstop|cpyp|cpyfp|setp|setfp|stzg|stz2g|st2g|stzgm|ldg|ldgm|stgm|irg|gmi|addg|subg|subp|tagp)[a-z0-9]*[[:space:]]'
fp16_pattern='(fcvtl2? v[0-9]+\.4s, v[0-9]+\.(4h|8h)|fcvtn2? v[0-9]+\.(4h|8h), v[0-9]+\.4s|(fadd|fsub|fmul|fdiv|fmla|fmls|fmax|fmin|fmaxnm|fminnm|fsqrt|frecpe|frsqrte|fcmeq|fcmge|fcmgt|fcmle|fcmlt|frecps|frsqrts) v[0-9]+\.(4h|8h)|(fcvt|fadd|fsub|fmul|fdiv|fmax|fmin|fsqrt|fmov|fcmp|fcsel) h[0-9]+)'
# Reject optional post-ARMv8.0 instruction families not covered by the LSE shim.
sve_sme_pattern='^[[:space:]]*[[:xdigit:]]+:[[:space:]]+[[:xdigit:][:space:]]+[[:space:]]+[a-z0-9.]+[[:space:]].*([[:space:],])(z[0-9]+([.][bhsd])?|p[0-9]+([.][bhsd])?|za[0-9]*([.][bhsd])?|zt0)([[:space:],/]|$)'
pauth_rng_pattern='^[[:space:]]*[[:xdigit:]]+:[[:space:]]+[[:xdigit:][:space:]]+[[:space:]]+(pacia|pacib|autia|autib|paciasp|pacibsp|autiasp|autibsp|xpaci|xpacd|xpaclri|pacga|braa|brab|blraa|blrab|retaa|retab|eretaa|eretab|ldraa|ldrab|straa|strab|ld64b|st64b|st64bv|st64bv0|rndr|rndrrs|rmif|setf8|setf16|cfinv|axflag|xaflag)[a-z0-9]*[[:space:]]'
crypto_pattern='^[[:space:]]*[[:xdigit:]]+:[[:space:]]+[[:xdigit:][:space:]]+[[:space:]]+(fcmla|fcadd|bfmmla|bfmlalb|bfmlalt|bfdot|bfmlal|sha512h|sha512h2|sha512su0|sha512su1|eor3|rax1|xar|bcax|sm3partw1|sm3partw2|sm4e|sm4ekey)[a-z0-9]*[[:space:]]'
sb_pattern='^[[:space:]]*[[:xdigit:]]+:[[:space:]]+[[:xdigit:][:space:]]+[[:space:]]+sb[[:space:]]'
stg_pattern='^[[:space:]]*[[:xdigit:]]+:[[:space:]]+[[:xdigit:][:space:]]+[[:space:]]+stg[[:space:]]'
found=0
total=0
stg_sites=0
ntdll_found=0
win32u_found=0
lsteamclient_found=0

while IFS= read -r library; do
    relative="${library#"$WORK"/}"
    relative="${relative#./}"
    [[ -f "$library" ]] || continue
    if ! "$READELF" -h "$library" >/dev/null 2>&1; then continue; fi
    if ! "$READELF" -h "$library" | grep -q 'Machine:.*AArch64'; then continue; fi
    disassembly="$library.dis"
    "$OBJDUMP" -d "$library" > "$disassembly"
    if grep -Eiq "$unsupported_pattern" "$disassembly"; then
        if [[ "$relative" == fexcore/* || "$relative" == box64/* || "$relative" == wowbox64/* ]]; then
            echo "Review runtime HWCAP dispatch for post-ARMv8.0 opcodes in $relative"
            grep -Ei "$unsupported_pattern" "$disassembly" | head -10 || true
        else
            echo "Unsupported non-LSE ARM extension found in Proton runtime $relative" >&2
            grep -Ei "$unsupported_pattern" "$disassembly" | head -10 >&2 || true
            exit 1
        fi
    fi
    if grep -Eiq "$fp16_pattern" "$disassembly"; then
        if [[ "$relative" == fexcore/* || "$relative" == box64/* || "$relative" == wowbox64/* ]]; then
            echo "Review runtime HWCAP dispatch for FP16 instructions in $relative"
            grep -Ei "$fp16_pattern" "$disassembly" | head -10 || true
        else
            echo "ARMv8.2 FP16 instructions found in Proton runtime $relative" >&2
            grep -Ei "$fp16_pattern" "$disassembly" | head -10 >&2 || true
            exit 1
        fi
    fi
    for extension_pattern in "$sve_sme_pattern" "$pauth_rng_pattern" "$crypto_pattern" "$sb_pattern"; do
        if grep -Eiq "$extension_pattern" "$disassembly"; then
            if [[ "$relative" == fexcore/* || "$relative" == box64/* || "$relative" == wowbox64/* ]]; then
                echo "Review runtime HWCAP dispatch for newer instructions in $relative"
                grep -Ei "$extension_pattern" "$disassembly" | head -10 || true
            else
                echo "Unsupported post-ARMv8.0 instruction found in Proton runtime $relative" >&2
                grep -Ei "$extension_pattern" "$disassembly" | head -10 >&2 || true
                exit 1
            fi
        fi
    done
    stg_count="$(grep -Eic "$stg_pattern" "$disassembly" || true)"
    if [[ "$stg_count" -gt 0 ]]; then
        echo "MTE STG no-op sites: $stg_count in $relative"
        stg_sites=$((stg_sites + stg_count))
        if grep -Eiq 'stg[[:space:]]+x[0-9]+,[[:space:]]*\[[^]]+\](!|,[[:space:]]*#)' "$disassembly"; then
            if [[ "$relative" == fexcore/* || "$relative" == box64/* || "$relative" == wowbox64/* ]]; then
                echo "Review runtime HWCAP dispatch for non-offset MTE STG in $relative"
            else
                echo "Unsupported pre/post-indexed MTE STG form found in Proton runtime $relative" >&2
                exit 1
            fi
        fi
    fi
    count="$(grep -Eic "$pattern" "$disassembly" || true)"
    if [[ "$count" -gt 0 ]]; then
        echo "LSE instructions: $count in $relative"
        if [[ "$relative" == box64/* ]]; then
            echo "NOTE: Box64 LSE sites are covered by the conditional preload on hosts without HWCAP atomics; verify its own feature dispatch as well."
        fi
        found=$((found + 1))
        total=$((total + count))
        if [[ "$relative" == "lib/wine/aarch64-unix/ntdll.so" ]]; then ntdll_found=1; fi
        if [[ "$relative" == "lib/wine/aarch64-unix/win32u.so" ]]; then win32u_found=1; fi
        if [[ "$relative" == "lib/wine/aarch64-unix/lsteamclient.so" ]]; then lsteamclient_found=1; fi
    fi
done < "$WORK/all-files.txt"

if [[ "$found" -eq 0 ]]; then
    echo "No LSE opcodes found in Proton 11.0-7 or the bundled ARM64 runtimes."
else
    echo "Audited Proton 11.0-7 plus bundled FEXCore/Box64/WOWBox64: $found LSE-using ELF files ($total LSE sites)"
    echo "LSE-bearing libraries: ntdll=$ntdll_found win32u=$win32u_found lsteamclient=$lsteamclient_found"
fi
echo "MTE STG no-op sites: $stg_sites"
