package com.example.tnenglish.util;

import java.util.ArrayList;
import java.util.List;


public final class CsvParser {

    private CsvParser() {}

    public static List<String> parseLine(String line) {
        List<String> result = new ArrayList<>();
        StringBuilder field = new StringBuilder();
        boolean inQuotes = false;
        for (int i = 0; i < line.length(); i++) {
            char c = line.charAt(i);
            if (inQuotes) {
                if (c == '"') {
                    if (i + 1 < line.length() && line.charAt(i + 1) == '"') {
                        field.append('"');
                        i++;
                    } else {
                        inQuotes = false;
                    }
                } else {
                    field.append(c);
                }
            } else {
                if (c == ',') {
                    result.add(field.toString());
                    field.setLength(0);
                } else if (c == '"') {
                    inQuotes = true;
                } else {
                    field.append(c);
                }
            }
        }
        result.add(field.toString());
        return result;
    }

    public static String emptyToNull(String s) {
        if (s == null) return null;
        String t = s.trim();
        return t.isEmpty() ? null : t;
    }
}
