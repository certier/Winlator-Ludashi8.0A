package com.winlator.cmod.core;

/** Wine's native ARM64 signal fix; no preload library is involved. */
public final class SsbsSettings {
    private SsbsSettings() {}

    public static boolean resolve(boolean containerDefault, String gameOverride) {
        return resolve(containerDefault, gameOverride, ArmCpuFeatures.has("ssbs"));
    }

    /**
     * SSBS may only be forced when the host CPU advertises the feature.
     * A game/container preference cannot make an unsupported PSTATE bit safe.
     */
    public static boolean resolve(boolean containerDefault, String gameOverride, boolean hostSupportsSsbs) {
        boolean requested;
        if ("1".equals(gameOverride)) requested = true;
        else if ("0".equals(gameOverride)) requested = false;
        else requested = containerDefault;
        return requested && hostSupportsSsbs;
    }
}
