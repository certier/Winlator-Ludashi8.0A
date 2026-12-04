#!/usr/bin/env python3
"""Static regression checks for the ARMv8.0 LSE compatibility integration."""

import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCE = (ROOT / "app/src/main/cpp/lse-emu/lse_emu.c").read_text()
BUILD = (ROOT / ".github/scripts/build-lse-emu.sh").read_text()
BUILD_WORKFLOW = (ROOT / ".github/workflows/build.yml").read_text()
STEAM_WORKFLOW = (ROOT / ".github/workflows/steam-port.yml").read_text()
X11_WORKFLOW = (ROOT / ".github/workflows/native-x11-test.yml").read_text()
LAUNCHER = (ROOT / "app/src/main/java/com/winlator/cmod/xenvironment/components/GuestProgramLauncherComponent.java").read_text()
FEX_OPTIONS = json.loads((ROOT / "app/src/main/assets/fexcore_env_vars.json").read_text())
CONTAINER = (ROOT / "app/src/main/java/com/winlator/cmod/container/Container.java").read_text()
DEFAULT_VERSION = (ROOT / "app/src/main/java/com/winlator/cmod/core/DefaultVersion.java").read_text()
PROTON_MANAGER = (ROOT / "app/src/main/java/com/winlator/cmod/core/ProtonPackageManager.java").read_text()
IMAGEFS_INSTALLER = (ROOT / "app/src/main/java/com/winlator/cmod/xenvironment/ImageFsInstaller.java").read_text()
PROTON_AUDIT = (ROOT / ".github/scripts/audit-proton-lse.sh").read_text()
QEMU_TEST = (ROOT / ".github/scripts/test-lse-emu-qemu.sh").read_text()
WINE_INFO = (ROOT / "app/src/main/java/com/winlator/cmod/core/WineInfo.java").read_text()
CPU_FEATURES = (ROOT / "app/src/main/java/com/winlator/cmod/core/ArmCpuFeatures.java").read_text()
SSBS_SETTINGS = (ROOT / "app/src/main/java/com/winlator/cmod/core/SsbsSettings.java").read_text()
FEX_HOST_FEATURES = (ROOT / "app/src/main/java/com/winlator/cmod/core/FexHostFeatures.java").read_text()
FEX_HOST_FEATURES_TEST = (ROOT / "app/src/test/java/com/winlator/cmod/core/FexHostFeaturesTest.java").read_text()

assert "getauxval(AT_HWCAP) & HWCAP_ATOMICS" in SOURCE
assert 'getenv("LSE_EMU")' in SOURCE
assert "getauxval(AT_PAGESZ)" in SOURCE
assert "getauxval(AT_HWCAP2) & HWCAP2_MTE" in SOURCE
assert "host_has_mte" in SOURCE
assert "emulate_mte_stg && !host_has_mte" in SOURCE
assert "LSE_EMU_MTE_STG" in LAUNCHER and "LSE_EMU_MTE_STG=1" in QEMU_TEST
assert 'if (wineInfo.isArm64EC()) execEnvVars.put("LSE_EMU_MTE_STG", "1");' in LAUNCHER
assert "0xFFE00C00u) == 0xD9200800u" in SOURCE
assert "st_mte_noops" in SOURCE
assert "__atomic_fetch_add(&st_traps" in SOURCE
assert "__atomic_fetch_add(&st_patched" in SOURCE
assert "__atomic_fetch_add(&st_failed" in SOURCE
assert "host_page_size - 1" in SOURCE
assert "page, host_page_size" in SOURCE
assert "pagesize=" in SOURCE
assert 'setenv("FEX_HOSTFEATURES", "disableatomics", 1)' in SOURCE
assert 'strcmp(configured, "off") == 0' in SOURCE
assert 'memcpy(merged + length, ",disableatomics", 15)' in SOURCE
assert "ensure_fex_disableatomics();" in SOURCE

host_features = next(item for item in FEX_OPTIONS if item["name"] == "FEX_HOSTFEATURES")
assert "disableatomics" in host_features["values"]
assert host_features["defaultValue"] == "off"

assert '-march=armv8-a' in BUILD
assert '-mno-outline-atomics' in BUILD
assert 'aarch64-linux-android28-clang' in BUILD
for workflow in (BUILD_WORKFLOW, STEAM_WORKFLOW, X11_WORKFLOW):
    assert "build-lse-emu.sh" in workflow
    assert "ndk;29.0.14206865" in workflow
assert 'libc.so.6' in BUILD
assert 'llvm-objdump' in BUILD

assert 'getAssets().open("lseemu/liblse_emu.so")' in LAUNCHER
assert "boolean needsLseEmu = wineInfo.isArm64EC()" in LAUNCHER
assert '|| !com.winlator.cmod.core.ArmCpuFeatures.has("atomics")' in LAUNCHER
assert "if (needsLseEmu)" in LAUNCHER
assert 'if (wineInfo.isArm64EC())' in LAUNCHER
assert 'mergePreloadValue(lseEmu.getAbsolutePath(), execEnvVars.get("LD_PRELOAD"))' in LAUNCHER
assert 'ArmCpuFeatures.has("atomics")' in LAUNCHER
assert "FexHostFeatures.ensureDisableAtomics(fexHostFeatures)" in LAUNCHER
assert "configuredFeatures + \",\" + DISABLE_ATOMICS" in FEX_HOST_FEATURES
assert "preservesOtherHostFeatureOverrides" in FEX_HOST_FEATURES_TEST
assert "appendsCanonicalTokenWhenExistingTokenHasWhitespace" in FEX_HOST_FEATURES_TEST
assert LAUNCHER.index('execEnvVars.putAll(this.envVars)') < LAUNCHER.index('ArmCpuFeatures.has("atomics")')
assert 'execEnvVars.put("LSE_EMU", "1")' in LAUNCHER
assert 'execEnvVars.put("LSE_EMU_PATCH", "1")' in LAUNCHER
assert 'new File(environment.getContext().getFilesDir(), "lse_emu.log")' in LAUNCHER
assert 'execEnvVars.put("LSE_EMU_LOG", lseLog.getAbsolutePath())' in LAUNCHER
assert "File.createTempFile(\"liblse_emu_\"" in LAUNCHER
assert "StandardCopyOption.ATOMIC_MOVE" in LAUNCHER

# Regression for container startup on networks that expose no DNS servers.
assert "connectivityManager != null" in LAUNCHER
assert "network != null" in LAUNCHER
assert "properties != null" in LAUNCHER
assert "if (!dnsServers.isEmpty())" in LAUNCHER

# A missing custom-env object must not crash startup before the null guard.
assert "private EnvVars envVars = new EnvVars();" in LAUNCHER
assert "this.envVars = envVars != null ? envVars : new EnvVars();" in LAUNCHER
assert "renderer != null && renderer.contains(\"Mali\")" in LAUNCHER
assert "emulator = Container.DEFAULT_EMULATOR;" in LAUNCHER
assert "emulator.equalsIgnoreCase(\"FEXCore\")" in LAUNCHER
assert 'ArmCpuFeatures.has("ssbs")' in LAUNCHER
assert "hostSupportsSsbs" in SSBS_SETTINGS
assert "return requested && hostSupportsSsbs;" in SSBS_SETTINGS
assert "common.retainAll(current);" in CPU_FEATURES
assert "box64Version = com.winlator.cmod.core.DefaultVersion.BOX64;" in LAUNCHER
assert "wowbox64Version = com.winlator.cmod.core.DefaultVersion.WOWBOX64;" in LAUNCHER
assert "fexcoreVersion = com.winlator.cmod.core.DefaultVersion.FEXCORE;" in LAUNCHER
assert "private String fexcoreVersion = DefaultVersion.FEXCORE;" in CONTAINER
assert "private String emulator = DEFAULT_EMULATOR;" in CONTAINER
assert "this.fexcoreVersion = version != null && !version.isEmpty() ? version : DefaultVersion.FEXCORE;" in CONTAINER
assert "this.emulator = emulator != null && !emulator.isEmpty() ? emulator : DEFAULT_EMULATOR;" in CONTAINER
assert "return renderer != null && renderer.contains(\"Mali\");" in DEFAULT_VERSION
assert '"proton-11.0-14.1-arm64ec", "DroidDeck Proton 11.0-14.1 arm64ec (experimental WCP)"' in PROTON_MANAGER
assert 'DEFAULT_IDENTIFIER = "proton-11.0-7-arm64ec"' in PROTON_MANAGER
assert "stevenmx2/winlator-imagefs-v2/releases/download/pnew2/" in PROTON_MANAGER
assert "119463787L" in PROTON_MANAGER
assert "112607135L" in PROTON_MANAGER
assert "proton-wine-11.0-7-arm64ec.wcp" in PROTON_MANAGER
assert "1ef0bb9efceb2278933b3fa2bfd374999b0d9a7c74045b67b9af8a9b5260f734" in PROTON_MANAGER
assert "downloadedPartSize != expectedPartSize" in PROTON_MANAGER
assert "verifySha256(output, packageInfo.sha256)" in PROTON_MANAGER
assert "TarCompressorUtils.Type.ZSTD, archiveFile, outFile" in IMAGEFS_INSTALLER
assert "1ef0bb9efceb2278933b3fa2bfd374999b0d9a7c74045b67b9af8a9b5260f734" in PROTON_AUDIT
assert 'proton-wine-11.0-7-arm64ec.wcp' in PROTON_AUDIT
assert "stevenmx2/winlator-imagefs-v2/releases/download/pnew2/" in PROTON_AUDIT
assert 'tar "${TAR_DECOMPRESS[@]}" -xf "$ARCHIVE" -C "$WORK"' in PROTON_AUDIT
assert 'find "$WORK" -type f ! -name' in PROTON_AUDIT
assert 'relative="${relative#./}"' in PROTON_AUDIT
assert "lib/wine/aarch64-unix/ntdll.so" in PROTON_AUDIT
assert "lib/wine/aarch64-unix/win32u.so" in PROTON_AUDIT
assert "unsupported_pattern" in PROTON_AUDIT
assert "sve_sme_pattern" in PROTON_AUDIT
assert "pauth_rng_pattern" in PROTON_AUDIT
assert "crypto_pattern" in PROTON_AUDIT
assert "sb_pattern" in PROTON_AUDIT
assert "zstd -q -t" in PROTON_AUDIT and "xz -t" in PROTON_AUDIT
assert 'TAR_DECOMPRESS=(-J)' in PROTON_AUDIT
assert "stzg|stz2g|st2g|stzgm|ldg|ldgm|stgm" in PROTON_AUDIT
assert "stg_pattern" in PROTON_AUDIT
assert "fexcore-2611.tzst" in PROTON_AUDIT
assert "box64-0.4.5.tzst" in PROTON_AUDIT
assert "wowbox64-0.4.2.tzst" in PROTON_AUDIT
assert "Box64 LSE sites are covered by the conditional preload" in PROTON_AUDIT
assert 'FEXCORE = "2611"' in DEFAULT_VERSION
assert 'BOX64 = "0.4.5"' in DEFAULT_VERSION
assert 'WOWBOX64 = "0.4.2"' in DEFAULT_VERSION
assert 'done < "$WORK/all-files.txt"' in PROTON_AUDIT
assert "fp16_pattern" in PROTON_AUDIT
assert "fcvtl2?" in PROTON_AUDIT and "fcvtn2?" in PROTON_AUDIT
assert "sqrdmlah|sqrdmlsh|ldlar|stllr|ldapur|stlur" in PROTON_AUDIT
assert "-march=armv8.3-a+lse" in QEMU_TEST
for opcode in ("ldaddal", "casal", "swpal", "ldapr", "ldset", "ldclral", "ldeoral",
               "ldaddalb", "ldaddalh", "casalb", "casalh", "swpalb", "swpalh", "caspal",
               "ldsmaxal", "ldsminal", "ldumaxal", "lduminal", "stadd", "ldaprb", "ldaprh"):
    assert opcode in QEMU_TEST
assert "LSE_EMU_PATCH=1" in QEMU_TEST
assert "pagesize=4096" in QEMU_TEST
assert "grep -q 'lse=0'" in QEMU_TEST and "grep -q 'mte=0'" in QEMU_TEST
assert "value = 5;\n    register u64 mte_address" in QEMU_TEST
assert ".inst 0xD9200908" in QEMU_TEST
assert "mte_noops=1" in QEMU_TEST
assert "mte_stg=1" in QEMU_TEST
assert "traps=24 " in QEMU_TEST
assert "volatile int repetitions = 4" in QEMU_TEST
assert "__attribute__((noinline)) static u64 add_once" in QEMU_TEST
assert 'strcmp(fex_features, "disablesve,disableatomics")' in QEMU_TEST
assert 'Pattern.compile("^(wine|proton)' in WINE_INFO
assert re.match(r"^(wine|proton)-([0-9.]+)-?([0-9.]+)?-(x86|x86_64|arm64ec)$", "proton-11.0-14.1-arm64ec")

print("ARMv8.0 LSE integration regression checks passed")
