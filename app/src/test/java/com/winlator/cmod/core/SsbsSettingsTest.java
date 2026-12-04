package com.winlator.cmod.core;

import org.junit.Test;
import static org.junit.Assert.*;

public class SsbsSettingsTest {
    @Test public void absentOrInvalidGameSettingInheritsContainer() {
        for (String value : new String[] {null, "", "invalid"}) {
            assertTrue(SsbsSettings.resolve(true, value, true));
            assertFalse(SsbsSettings.resolve(false, value, true));
        }
    }

    @Test public void gameOverrideWinsInBothDirections() {
        assertTrue(SsbsSettings.resolve(false, "1", true));
        assertFalse(SsbsSettings.resolve(true, "0", true));
    }
    @Test public void unsupportedHostCannotBeForcedByContainerOrGame() {
        assertFalse(SsbsSettings.resolve(true, null, false));
        assertFalse(SsbsSettings.resolve(false, "1", false));
        assertFalse(SsbsSettings.resolve(true, "1", false));
    }

    @Test public void supportedHostRespectsContainerAndGameOverrides() {
        assertTrue(SsbsSettings.resolve(true, null, true));
        assertTrue(SsbsSettings.resolve(false, "1", true));
        assertFalse(SsbsSettings.resolve(true, "0", true));
    }

    @Test public void defaultResolverUsesDetectedHostFeature() {
        assertEquals(ArmCpuFeatures.has("ssbs"), SsbsSettings.resolve(true, null));
        assertFalse(SsbsSettings.resolve(false, "1", false));
    }

}
