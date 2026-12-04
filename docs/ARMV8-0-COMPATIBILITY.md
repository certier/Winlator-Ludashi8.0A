# ARMv8.0 LSE compatibility

This branch vendors [SildurFX/LSE-Emu](https://github.com/SildurFX/LSE-Emu) at
commit `8bc9548ac6fd24a8d506b266b17ba8d0e71a9b01` under GPL-3.0-or-later.
It emulates ARMv8.1 Large System Extension atomics and LDAPR on ARMv8.0
AArch64 hosts.

## Android ABI and launch integration

The launcher passes `LD_PRELOAD` to an Android child process and already uses
Bionic libraries there. The helper is therefore built for the **Android Bionic
ABI**, not guest glibc. The build uses the project's pinned Android NDK 29
compiler with an ARMv8.0 baseline and stages the result as
`app/src/main/assets/lseemu/liblse_emu.so`.

For local builds, install NDK `29.0.14206865` and run
`bash .github/scripts/build-lse-emu.sh` before invoking Gradle.

For ARM64EC Wine/Proton launches, and for Box64 when the host lacks LSE, the
launcher extracts the helper into app-private ImageFS storage, prepends it to
the Bionic `LD_PRELOAD` list without discarding existing entries, and enables
`LSE_EMU=1` and `LSE_EMU_PATCH=1`. Emulator diagnostics are written to
the app-private `files/lse_emu.log` so they remain available even when the launcher
redirects child-process stderr. The log records detected LSE/MTE support, page
size, trapped instruction counts, patch successes/failures and STG fallbacks.
The helper checks `AT_HWCAP.HWCAP_ATOMICS` and `AT_HWCAP2.HWCAP2_MTE` itself;
it installs a signal handler only when LSE is missing or an explicitly
requested MTE STG fallback is needed.

On ARMv8.0, it emulates trapped LSE instructions and optionally patches hot
sites to ARMv8.0 load-exclusive/store-exclusive sequences. The Java launcher
also appends `disableatomics` to FEXCore's comma-separated `FEX_HOSTFEATURES`
setting before process start when the host lacks LSE; an empty or `off` setting
becomes `disableatomics`. Other user-selected feature overrides are preserved.
The preload constructor applies the same merge as a defensive fallback. FEXCore
therefore selects its ARMv8.0-safe LL/SC implementation even if the preload shim
fails to load.

The launcher also intersects the `Features` lines from every CPU in
`/proc/cpuinfo` before applying `WINE_FORCE_SSBS`. A container or game cannot
force SSBS on a host that does not advertise it; supported hosts retain the
existing user preference.

The launcher sets `LSE_EMU_MTE_STG=1` for ARM64EC Wine/Proton so the helper
recognizes the audited offset-form MTE `STG` instruction. On a host without
MTE, allocation-tag writes are no-ops because that host has no allocation-tag
storage or tag checking; other MTE instruction families in Proton binaries are
rejected, while bundled emulator binaries are reported for HWCAP-dispatch review.

The patcher reads `AT_PAGESZ` at process startup and aligns `mprotect` to the
actual 4 KB or 16 KB page size. Android SELinux may still deny executable
anonymous mappings or code-page writes; in that case the helper falls back to
signal-based emulation, which is correct but slower. The helper does not cover RDM or unrelated ARM extensions, static
binaries, 32-bit processes, or code that bypasses the dynamic loader.

## Snapdragon 662 / SM6115 reference profile

The [AArch64 SoC feature table](https://gpages.juszkiewicz.com.pl/arm-socs-table/arm-socs.html)
lists Snapdragon 662 (SM6115) as ARMv8.0 Kryo 2xx, with CRC32 present but
LSE atomics, SSBS, RDM, dot-product and FP16 absent. That profile matches the
compatibility policy here: keep FEXCore's CRC32 baseline, emulate LSE, and
never force SSBS when the host does not advertise it. The Proton binary audit
also rejects the listed non-LSE extension families.

## Default Proton 11.0-7 audit target

The automated binary audit downloads the exact default package registered by
`ProtonPackageManager`: `proton-wine-11.0-7-arm64ec.wcp` from the pinned
`pnew2` release asset in the canonical `stevenmx2/winlator-imagefs-v2`
repository. It verifies SHA-256
`1ef0bb9efceb2278933b3fa2bfd374999b0d9a7c74045b67b9af8a9b5260f734`.
It inspects every AArch64 ELF in the package's `bin/` and
`lib/wine/aarch64-unix/` trees for LSE and unsupported non-baseline opcodes,
including RDM, FP16, dot-product, MTE, SVE/SME, pointer authentication, RNG,
BF16/FCMA, newer crypto, and newer atomic-memory operations. The audit is
intentionally tied to the exact default runtime, rather than using a different
Proton build as a proxy. The same scanner also inspects the bundled
FEXCore 2611, Box64 0.4.5 and WOWBox64 0.4.2 host runtimes. Actual opcode counts
and CI results must come from the workflow run; they are not assumed here.

## Alternate Proton layer

The package catalog exposes `proton-11.0-14.1-arm64ec` (DroidDeck Proton
11.0-14.1) as an optional experimental comparison runtime. The pinned asset is
the upstream v19 **GameNative-format** WCP, verified against its published
SHA-256; the separate CMOD/Ludashi Wine WCP is distributed as a workflow
artifact rather than a public release asset. This experimental entry uses the
standard `bin/`, `lib/`, and `share/` Wine tree and is not the default.

The upstream v19 notes report device testing on a Pocket FIT Elite. That does
not establish compatibility on other devices or ARMv8.0 phones.

The corresponding ARM64EC Wine artifact was inspected separately: its
`bin/wine` is an Android API 28 AArch64 PIE using
`/system/bin/linker64`; `ntdll.so` and `win32u.so` contain real LSE
instructions including CASAL, SWPAL, LDADDAL and LDSET. An audit of all 35
ARM64EC Wine Unix shared libraries found LSE opcodes in 10 libraries (125
instruction sites in this build, including 100 in `lsteamclient.so`). This
confirms both the Bionic preload ABI and the need to cover these instructions
across the runtime, not just in `ntdll.so`. A scan for the unsupported RDM,
LOR, LDAPUR/STLUR, dot-product, FP16, SVE and SME instruction families found
none in those 35 Unix libraries; BTI hint instructions are present and are
NOPs on cores without BTI.
