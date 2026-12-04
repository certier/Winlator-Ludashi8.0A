package com.winlator.cmod.core;

import java.io.BufferedReader;
import java.io.FileReader;
import java.io.IOException;
import java.util.Collections;
import java.util.HashSet;
import java.util.Locale;
import java.util.Set;

/** Reads the common AArch64 feature set advertised for every online CPU. */
public final class ArmCpuFeatures {
    private static final Set<String> FEATURES = readFeatures();

    private ArmCpuFeatures() {}

    public static boolean has(String feature) {
        return feature != null && FEATURES.contains(feature.toLowerCase(Locale.ROOT));
    }

    private static Set<String> readFeatures() {
        try (BufferedReader reader = new BufferedReader(new FileReader("/proc/cpuinfo"))) {
            return parseFeatures(reader);
        } catch (IOException | SecurityException ignored) {
            return Collections.emptySet();
        }
    }

    static Set<String> parseFeatures(BufferedReader reader) throws IOException {
        Set<String> common = null;
        String line;
        while ((line = reader.readLine()) != null) {
            String trimmed = line.trim();
            if (!trimmed.startsWith("Features")) continue;
            int separator = trimmed.indexOf(':');
            if (separator < 0) continue;

            Set<String> current = new HashSet<>();
            String value = trimmed.substring(separator + 1).trim();
            if (!value.isEmpty()) {
                for (String feature : value.split("\\s+")) {
                    current.add(feature.toLowerCase(Locale.ROOT));
                }
            }

            if (common == null) common = current;
            else common.retainAll(current);
        }
        return common == null ? Collections.emptySet() : Collections.unmodifiableSet(common);
    }
}
