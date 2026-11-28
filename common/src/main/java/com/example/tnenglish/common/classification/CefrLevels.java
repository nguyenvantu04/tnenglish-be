package com.example.tnenglish.common.classification;

import java.util.Set;

/** Stable CEFR codes. Collection classification states are not language levels. */
public final class CefrLevels {
    public static final Set<String> CODES = Set.of("A1", "A2", "B1", "B2", "C1", "C2");
    private CefrLevels() {}
    public static boolean contains(String code) { return code != null && CODES.contains(code); }
    public static boolean inherits(String code) { return contains(code); }
    public static boolean unitEditable(String code) { return code == null || "MULTI".equals(code) || "UNKNOWN".equals(code); }
}
