package com.winlator.cmod.core;

/** Utilities for composing FEXCore host-feature overrides. */
public final class FexHostFeatures {
    private static final String DISABLE_ATOMICS = "disableatomics";

    private FexHostFeatures() {}

    /**
     * Ensures FEXCore never emits host LSE atomics on an ARMv8.0 CPU while
     * preserving any other comma-separated host-feature overrides.
     */
    public static String ensureDisableAtomics(String configuredFeatures) {
        if (configuredFeatures == null || configuredFeatures.trim().isEmpty()
                || "off".equalsIgnoreCase(configuredFeatures.trim())) {
            return DISABLE_ATOMICS;
        }

        for (String feature : configuredFeatures.split(",")) {
            if (DISABLE_ATOMICS.equals(feature)) {
                return configuredFeatures;
            }
        }
        return configuredFeatures + "," + DISABLE_ATOMICS;
    }
}
