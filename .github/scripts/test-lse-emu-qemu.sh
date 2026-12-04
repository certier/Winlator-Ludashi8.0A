#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
WORK="${RUNNER_TEMP:-/tmp}/lse-emu-qemu-test"
rm -rf "$WORK"
mkdir -p "$WORK"

CC="${AARCH64_LINUX_GNU_CC:-aarch64-linux-gnu-gcc}"
QEMU="${QEMU_AARCH64:-qemu-aarch64}"
OBJDUMP="${AARCH64_LINUX_GNU_OBJDUMP:-aarch64-linux-gnu-objdump}"
SOURCE="$ROOT/app/src/main/cpp/lse-emu/lse_emu.c"
LIB="$WORK/liblse_emu.so"
PROGRAM="$WORK/lse-instruction-test"
LOG="$WORK/run.log"

command -v "$CC" >/dev/null
command -v "$QEMU" >/dev/null
command -v "$OBJDUMP" >/dev/null
test -d /usr/aarch64-linux-gnu

"$CC" -shared -fPIC -O2 -march=armv8-a -mno-outline-atomics \
    -Wall -Wextra -Wno-unused-parameter -Wl,-z,now \
    -o "$LIB" "$SOURCE" -ldl

cat > "$WORK/test.c" <<'EOF'
#include <stdlib.h>
#include <string.h>
typedef unsigned char u8;
typedef unsigned short u16;
typedef unsigned int u32;
typedef unsigned long u64;
typedef signed long s64;
extern int puts(const char *);

__attribute__((noinline)) static u64 add_once(u64 *address, u64 operand) {
    u64 old;
    __asm__ volatile("ldaddal %x[operand], %x[old], [%[address]]"
                     : [old] "=r"(old)
                     : [operand] "r"(operand), [address] "r"(address)
                     : "memory");
    return old;
}

int main(void) {
    const char *fex_features = getenv("FEX_HOSTFEATURES");
    if (!fex_features || strcmp(fex_features, "disablesve,disableatomics") != 0) return 35;

    _Alignas(16) u64 value = 5;
    u64 operand = 3, old = 0;
    // Revisit one PC so the first SIGILL installs a stub and later loop
    // iterations execute the patched branch rather than the slow handler.
    volatile int repetitions = 4;
    while (repetitions-- > 0) old = add_once(&value, operand);
    if (old != 14 || value != 17) return 11;

    value = 8; // Reset after the LDADD loop before testing successful CAS.
    u64 expected = 8, desired = 12;
    __asm__ volatile("casal %x[expected], %x[desired], [%[address]]"
                     : [expected] "+r"(expected)
                     : [desired] "r"(desired), [address] "r"(&value)
                     : "memory");
    if (expected != 8 || value != 12) return 12;

    u64 replacement = 21;
    __asm__ volatile("swpal %x[replacement], %x[old], [%[address]]"
                     : [old] "=r"(old)
                     : [replacement] "r"(replacement), [address] "r"(&value)
                     : "memory");
    if (old != 12 || value != 21) return 13;

    u64 loaded = 0;
    __asm__ volatile("ldapr %x[loaded], [%[address]]"
                     : [loaded] "=r"(loaded)
                     : [address] "r"(&value)
                     : "memory");
    if (loaded != 21) return 14;

    operand = 2;
    __asm__ volatile("ldset %x[operand], %x[old], [%[address]]"
                     : [old] "=r"(old)
                     : [operand] "r"(operand), [address] "r"(&value)
                     : "memory");
    if (old != 21 || value != 23) return 15;

    value = 0xff;
    operand = 0x0f;
    __asm__ volatile("ldclral %x[operand], %x[old], [%[address]]"
                     : [old] "=r"(old)
                     : [operand] "r"(operand), [address] "r"(&value)
                     : "memory");
    if (old != 0xff || value != 0xf0) return 16;

    value = 0xf0;
    __asm__ volatile("ldeoral %x[operand], %x[old], [%[address]]"
                     : [old] "=r"(old)
                     : [operand] "r"(operand), [address] "r"(&value)
                     : "memory");
    if (old != 0xf0 || value != 0xff) return 17;

    u8 byte_value = 5;
    u32 w_operand = 3, w_old = 0;
    __asm__ volatile("ldaddalb %w[operand], %w[old], [%[address]]"
                     : [old] "=r"(w_old)
                     : [operand] "r"(w_operand), [address] "r"(&byte_value)
                     : "memory");
    if (w_old != 5 || byte_value != 8) return 18;

    u16 half_value = 5;
    __asm__ volatile("ldaddalh %w[operand], %w[old], [%[address]]"
                     : [old] "=r"(w_old)
                     : [operand] "r"(w_operand), [address] "r"(&half_value)
                     : "memory");
    if (w_old != 5 || half_value != 8) return 19;

    byte_value = 8;
    w_operand = 8;
    u32 w_desired = 9;
    __asm__ volatile("casalb %w[expected], %w[desired], [%[address]]"
                     : [expected] "+r"(w_operand)
                     : [desired] "r"(w_desired), [address] "r"(&byte_value)
                     : "memory");
    if (w_operand != 8 || byte_value != 9) return 20;

    half_value = 8;
    w_operand = 8;
    w_desired = 9;
    __asm__ volatile("casalh %w[expected], %w[desired], [%[address]]"
                     : [expected] "+r"(w_operand)
                     : [desired] "r"(w_desired), [address] "r"(&half_value)
                     : "memory");
    if (w_operand != 8 || half_value != 9) return 21;

    byte_value = 12;
    w_operand = 21;
    __asm__ volatile("swpalb %w[replacement], %w[old], [%[address]]"
                     : [old] "=r"(w_old)
                     : [replacement] "r"(w_operand), [address] "r"(&byte_value)
                     : "memory");
    if (w_old != 12 || byte_value != 21) return 22;

    half_value = 12;
    __asm__ volatile("swpalh %w[replacement], %w[old], [%[address]]"
                     : [old] "=r"(w_old)
                     : [replacement] "r"(w_operand), [address] "r"(&half_value)
                     : "memory");
    if (w_old != 12 || half_value != 21) return 23;

    _Alignas(16) u64 pair[2] = {1, 2};
    register u64 expected0 __asm__("x0") = 1;
    register u64 expected1 __asm__("x1") = 2;
    register u64 desired0 __asm__("x2") = 3;
    register u64 desired1 __asm__("x3") = 4;
    register u64 *pair_address __asm__("x4") = pair;
    __asm__ volatile("caspal %x[e0], %x[e1], %x[d0], %x[d1], [%[address]]"
                     : [e0] "+r"(expected0), [e1] "+r"(expected1),
                       [d0] "+r"(desired0), [d1] "+r"(desired1)
                     : [address] "r"(pair_address)
                     : "memory");
    if (expected0 != 1 || expected1 != 2 || pair[0] != 3 || pair[1] != 4) return 24;

    value = (u64)-5;
    operand = (u64)-3;
    __asm__ volatile("ldsmaxal %x[operand], %x[old], [%[address]]"
                     : [old] "=r"(old)
                     : [operand] "r"(operand), [address] "r"(&value)
                     : "memory");
    if ((long)old != -5 || (long)value != -3) return 25;

    value = 5;
    operand = 3;
    __asm__ volatile("ldsminal %x[operand], %x[old], [%[address]]"
                     : [old] "=r"(old)
                     : [operand] "r"(operand), [address] "r"(&value)
                     : "memory");
    if (old != 5 || value != 3) return 26;

    value = 5;
    operand = 8;
    __asm__ volatile("ldumaxal %x[operand], %x[old], [%[address]]"
                     : [old] "=r"(old)
                     : [operand] "r"(operand), [address] "r"(&value)
                     : "memory");
    if (old != 5 || value != 8) return 27;

    value = 8;
    operand = 5;
    __asm__ volatile("lduminal %x[operand], %x[old], [%[address]]"
                     : [old] "=r"(old)
                     : [operand] "r"(operand), [address] "r"(&value)
                     : "memory");
    if (old != 8 || value != 5) return 28;

    value = 10;
    operand = 2;
    __asm__ volatile("stadd %x[operand], [%[address]]"
                     :
                     : [operand] "r"(operand), [address] "r"(&value)
                     : "memory");
    if (value != 12) return 29;

    byte_value = 42;
    __asm__ volatile("ldaprb %w[loaded], [%[address]]"
                     : [loaded] "=r"(w_old)
                     : [address] "r"(&byte_value)
                     : "memory");
    if (w_old != 42) return 30;

    half_value = 0x1234;
    __asm__ volatile("ldaprh %w[loaded], [%[address]]"
                     : [loaded] "=r"(w_old)
                     : [address] "r"(&half_value)
                     : "memory");
    if (w_old != 0x1234) return 31;

    u32 word_value = 0x12345678;
    __asm__ volatile("ldapr %w[loaded], [%[address]]"
                     : [loaded] "=r"(w_old)
                     : [address] "r"(&word_value)
                     : "memory");
    if (w_old != 0x12345678) return 32;

    _Alignas(8) u32 pair32[2] = {1, 2};
    register u64 expected32_0 __asm__("x0") = 1;
    register u64 expected32_1 __asm__("x1") = 2;
    register u64 desired32_0 __asm__("x2") = 3;
    register u64 desired32_1 __asm__("x3") = 4;
    register u64 *pair32_address __asm__("x4") = (u64 *)pair32;
    __asm__ volatile("caspal %w[e0], %w[e1], %w[d0], %w[d1], [%[address]]"
                     : [e0] "+r"(expected32_0), [e1] "+r"(expected32_1),
                       [d0] "+r"(desired32_0), [d1] "+r"(desired32_1)
                     : [address] "r"(pair32_address)
                     : "memory");
    if ((u32)expected32_0 != 1 || (u32)expected32_1 != 2 || pair32[0] != 3 || pair32[1] != 4) return 33;

    value = 5;
    register u64 mte_address __asm__("x8") = (u64)&value;
    __asm__ volatile(".inst 0xD9200908" : : "r"(mte_address) : "memory");
    if (value != 5) return 34;

    puts("LSE atomic family, size, ordering, LDAPR and MTE STG emulation passed");
    return 0;
}
EOF
"$CC" -O2 -march=armv8.3-a+lse "$WORK/test.c" -o "$PROGRAM"

"$OBJDUMP" -d "$LIB" > "$WORK/lib.dis"
if grep -Eiq '^[[:space:]]*[[:xdigit:]]+:[[:space:]]+[[:xdigit:][:space:]]+[[:space:]]+(ldadd|ldclr|ldeor|ldset|ldsmax|ldsmin|ldumax|ldumin|stadd|stclr|steor|stset|cas|casp|swp|ldapr)[a-z]{0,3}[[:space:]]' "$WORK/lib.dis"; then
    echo "The emulator library contains ARMv8.1 LSE opcodes" >&2
    exit 1
fi
"$OBJDUMP" -d "$PROGRAM" > "$WORK/program.dis"
for instruction in ldaddal casal swpal ldapr ldset ldclral ldeoral ldaddalb ldaddalh casalb casalh swpalb swpalh caspal ldsmaxal ldsminal ldumaxal lduminal stadd ldaprb ldaprh stg; do
    grep -Eiq "[[:space:]]${instruction}[[:space:]]" "$WORK/program.dis" || {
        echo "The test binary is missing ${instruction}" >&2
        exit 1
    }
done

set +e
"$QEMU" -cpu cortex-a57 -L /usr/aarch64-linux-gnu \
    -E "LD_PRELOAD=$LIB" -E LSE_EMU=1 -E LSE_EMU_PATCH=1 -E LSE_EMU_MTE_STG=1 -E LSE_EMU_STATS=1 -E FEX_HOSTFEATURES=disablesve -E "LSE_EMU_LOG=$WORK/lse.log" \
    "$PROGRAM" 2>&1 | tee "$LOG"
qemu_status=${PIPESTATUS[0]}
set -e
cat "$WORK/lse.log" || true
if [[ "$qemu_status" -ne 0 ]]; then exit "$qemu_status"; fi
grep -q "LSE atomic family, size, ordering, LDAPR and MTE STG emulation passed" "$LOG"
grep -Eq 'traps=[1-9][0-9]*' "$LOG"
grep -Eq 'patched=[1-9][0-9]*' "$LOG"
grep -q 'lse=0' "$WORK/lse.log"
grep -q 'mte=0' "$WORK/lse.log"
grep -q 'pagesize=4096' "$WORK/lse.log"
grep -q 'traps=24 ' "$WORK/lse.log"
grep -q 'mte_stg=1' "$WORK/lse.log"
grep -q 'mte_noops=1' "$WORK/lse.log"
