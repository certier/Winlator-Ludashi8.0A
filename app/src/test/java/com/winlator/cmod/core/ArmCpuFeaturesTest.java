package com.winlator.cmod.core;

import org.junit.Test;
import java.io.BufferedReader;
import java.io.StringReader;
import java.util.Set;
import static org.junit.Assert.*;

public class ArmCpuFeaturesTest {
    @Test public void intersectsFeaturesAcrossAllCores() throws Exception {
        String cpuInfo =
                "processor : 0\nFeatures : fp asimd crc32 atomics ssbs\n" +
                "processor : 1\nFeatures : fp asimd crc32 atomics\n";
        Set<String> features = ArmCpuFeatures.parseFeatures(
                new BufferedReader(new StringReader(cpuInfo)));

        assertTrue(features.contains("crc32"));
        assertTrue(features.contains("atomics"));
        assertTrue(features.contains("asimd"));
        assertFalse(features.contains("ssbs"));
    }

    @Test public void disablesFeatureWhenAnyOnlineCoreLacksIt() throws Exception {
        String cpuInfo =
                "processor : 0\nFeatures : fp asimd atomics\n" +
                "processor : 1\nFeatures : fp asimd\n";
        Set<String> features = ArmCpuFeatures.parseFeatures(
                new BufferedReader(new StringReader(cpuInfo)));
        assertFalse(features.contains("atomics"));
    }

    @Test public void handlesMissingOrEmptyFeatureLines() throws Exception {
        assertTrue(ArmCpuFeatures.parseFeatures(
                new BufferedReader(new StringReader("processor : 0\n"))).isEmpty());
        assertTrue(ArmCpuFeatures.parseFeatures(
                new BufferedReader(new StringReader("Features :\n"))).isEmpty());
    }
}
