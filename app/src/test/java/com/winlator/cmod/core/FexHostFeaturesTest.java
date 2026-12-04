package com.winlator.cmod.core;

import org.junit.Test;
import static org.junit.Assert.assertEquals;

public class FexHostFeaturesTest {
    @Test public void emptyAndOffUseDisableAtomics() {
        assertEquals("disableatomics", FexHostFeatures.ensureDisableAtomics(null));
        assertEquals("disableatomics", FexHostFeatures.ensureDisableAtomics(""));
        assertEquals("disableatomics", FexHostFeatures.ensureDisableAtomics("off"));
    }

    @Test public void preservesOtherHostFeatureOverrides() {
        assertEquals("disablesve,disableatomics",
                FexHostFeatures.ensureDisableAtomics("disablesve"));
        assertEquals("enableatomics,disableatomics",
                FexHostFeatures.ensureDisableAtomics("enableatomics"));
        assertEquals("disablesve,disableatomics",
                FexHostFeatures.ensureDisableAtomics("disablesve,disableatomics"));
    }

    @Test public void appendsCanonicalTokenWhenExistingTokenHasWhitespace() {
        assertEquals("disablesve, disableatomics,disableatomics",
                FexHostFeatures.ensureDisableAtomics("disablesve, disableatomics"));
    }

    @Test public void requiresCanonicalLowercaseToken() {
        assertEquals("disableatomics,disablesve",
                FexHostFeatures.ensureDisableAtomics("disableatomics,disablesve"));
        assertEquals("DISABLEATOMICS,disableatomics",
                FexHostFeatures.ensureDisableAtomics("DISABLEATOMICS"));
    }
}
