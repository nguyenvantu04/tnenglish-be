package com.example.tnenglish.mediacore;

import java.math.BigDecimal;
import java.text.Normalizer;
import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * English alignment text, deliberately separate from the displayed/graded transcript.
 * A span owns ALL spoken words of an expression (including currency and units).
 * Unknown expressions are explicit; silently deleting digits/symbols is never a fallback.
 */
public final class SpokenTextNormalizer {
    private SpokenTextNormalizer() {}

    public record Span(int firstWord, int endWord, String display, List<String> readings, String problem) {
        public boolean supported() { return problem == null; }
    }

    private static final String[] SMALL = {"ZERO", "ONE", "TWO", "THREE", "FOUR", "FIVE", "SIX", "SEVEN", "EIGHT", "NINE",
            "TEN", "ELEVEN", "TWELVE", "THIRTEEN", "FOURTEEN", "FIFTEEN", "SIXTEEN", "SEVENTEEN", "EIGHTEEN", "NINETEEN"};
    private static final String[] TENS = {"", "", "TWENTY", "THIRTY", "FORTY", "FIFTY", "SIXTY", "SEVENTY", "EIGHTY", "NINETY"};
    private static final Pattern NUMBER = Pattern.compile("[+-]?(?:\\d{1,3}(?:,\\d{3})+|\\d+)(?:\\.\\d+)?");
    private static final Pattern MONEY = Pattern.compile("^(US\\$|USD|CAD|AUD|EUR|GBP|JPY|[$€£¥])\\s*([+-]?[\\d,.]+)$|^([+-]?[\\d,.]+)\\s*(USD|CAD|AUD|EUR|GBP|JPY|[$€£¥])$");
    private static final Pattern ORDINAL = Pattern.compile("^(\\d+)(ST|ND|RD|TH)$");
    private static final Pattern TIME = Pattern.compile("^(\\d{1,2}):(\\d{2})(?::(\\d{2}))?\\s*(AM|PM|A\\.M\\.|P\\.M\\.)?$");
    private static final Pattern UNIT = Pattern.compile("^([+-]?[\\d,.]+)\\s*(%|KG|KM|CM|MM|MG|ML|M|G|L|LB|LBS|OZ|MPH|KM/H|°C|°F)$");
    private static final Map<String, String> UNITS = Map.ofEntries(
            Map.entry("KG", "KILOGRAM"), Map.entry("KM", "KILOMETER"), Map.entry("CM", "CENTIMETER"),
            Map.entry("MM", "MILLIMETER"), Map.entry("MG", "MILLIGRAM"), Map.entry("ML", "MILLILITER"),
            Map.entry("M", "METER"), Map.entry("G", "GRAM"), Map.entry("L", "LITER"),
            Map.entry("LB", "POUND"), Map.entry("LBS", "POUND"), Map.entry("OZ", "OUNCE"));
    private static final Map<String, String> ABBREVIATIONS = Map.ofEntries(
            Map.entry("MR.", "MISTER"), Map.entry("MRS.", "MISSUS"), Map.entry("MS.", "MIZ"),
            Map.entry("DR.", "DOCTOR"), Map.entry("PROF.", "PROFESSOR"), Map.entry("JR.", "JUNIOR"),
            Map.entry("SR.", "SENIOR"), Map.entry("ETC.", "ET CETERA"));

    public static List<Span> spans(String transcript) {
        if (transcript == null || transcript.isBlank()) return List.of();
        String[] words = transcript.trim().split("\\s+");
        List<Span> out = new ArrayList<>();
        for (int i = 0; i < words.length;) {
            Span selected = null;
            // Longest expression first: e.g. US $ 10, 10 : 30 PM, 5 kg.
            for (int count = Math.min(4, words.length - i); count > 1; count--) {
                String raw = String.join(" ", java.util.Arrays.copyOfRange(words, i, i + count));
                List<String> readings = expression(clean(raw));
                if (readings != null) {
                    selected = new Span(i, i + count, raw, distinct(readings), readings.isEmpty() ? "UNSUPPORTED_EXPRESSION" : null);
                    break;
                }
            }
            if (selected == null) {
                String raw = words[i];
                String text = clean(raw);
                List<String> readings = expression(text);
                if (readings == null) readings = plain(text);
                boolean punctuation = text.isEmpty() || text.matches("[.,!?;:()\\[\\]\\\"]+");
                selected = new Span(i, i + 1, raw, distinct(readings), readings.isEmpty() && !punctuation
                        ? "UNSUPPORTED_EXPRESSION" : null);
            }
            out.add(selected);
            i = selected.endWord();
        }
        return List.copyOf(out);
    }

    /** True only between display expressions, never inside e.g. US $ 10 or 10 : 30 PM. */
    public static boolean canSplit(List<Span> spans, int displayWordBoundary) {
        return spans.stream().noneMatch(s -> s.firstWord() < displayWordBoundary && displayWordBoundary < s.endWord());
    }

    /** Protect a proposed cue boundary using both sides, including expressions spanning STT cues. */
    public static boolean canSplitBetween(String left, String right) {
        if (left == null || left.isBlank() || right == null || right.isBlank()) return true;
        String[] before = left.strip().split("\\s+"), after = right.strip().split("\\s+");
        String tail = String.join(" ", java.util.Arrays.copyOfRange(before, Math.max(0, before.length - 4), before.length));
        String head = String.join(" ", java.util.Arrays.copyOfRange(after, 0, Math.min(4, after.length)));
        return canSplit(spans(tail + " " + head), tail.split("\\s+").length);
    }

    /** Single-token compatibility; ambiguous values must be resolved against audio by the aligner. */
    public static String primary(String raw) {
        List<Span> spans = spans(raw);
        return spans.size() == 1 && spans.getFirst().supported() && !spans.getFirst().readings().isEmpty()
                ? spans.getFirst().readings().getFirst() : "";
    }

    private static String clean(String raw) {
        String s = raw.replace('\u2019', '\'').replace('\u2018', '\'').replace('`', '\'')
                .toUpperCase(Locale.ROOT).strip();
        // Sentence punctuation is not spoken; decimal separators and abbreviation dots are retained.
        s = s.replaceAll("^[\\p{Ps}\\p{Pi}\\\"!?;]+|[\\p{Pe}\\p{Pf}\\\"!?;,]+$", "");
        if (s.endsWith(".") && !s.matches("(?:[A-Z]\\.){2,}") && !ABBREVIATIONS.containsKey(s)
                && !Set.of("ST.", "NO.", "A.M.", "P.M.").contains(s)) s = s.substring(0, s.length() - 1);
        return s.strip();
    }

    /** null means not an expression; empty means recognized but unsupported, never partially normalized. */
    private static List<String> expression(String value) {
        if (value.isEmpty()) return List.of();
        String s = value.replaceAll("\\s*:\\s*", ":").replaceAll("^US\\s+\\$", Matcher.quoteReplacement("US$"));
        Matcher money = MONEY.matcher(s);
        if (money.matches()) {
            String currency = money.group(1) != null ? money.group(1) : money.group(4);
            String amount = money.group(2) != null ? money.group(2) : money.group(3);
            if (!NUMBER.matcher(amount).matches()) return List.of();
            return money(amount.replace(",", ""), currency);
        }
        Matcher unit = UNIT.matcher(s);
        if (unit.matches()) {
            if (!NUMBER.matcher(unit.group(1)).matches()) return List.of();
            List<String> values = numeric(unit.group(1), false);
            String suffix = unit.group(2);
            String name = suffix.equals("%") ? "PERCENT" : suffix.equals("MPH") ? "MILES PER HOUR"
                    : suffix.equals("KM/H") ? "KILOMETERS PER HOUR"
                    : suffix.equals("°C") ? "DEGREES CELSIUS" : suffix.equals("°F") ? "DEGREES FAHRENHEIT"
                    : UNITS.get(suffix) + (new BigDecimal(unit.group(1).replace(",", "")).abs().compareTo(BigDecimal.ONE) == 0 ? "" : "S");
            return values.stream().map(v -> v + " " + name).toList();
        }
        Matcher time = TIME.matcher(s);
        if (time.matches()) {
            int h = Integer.parseInt(time.group(1)), m = Integer.parseInt(time.group(2));
            if (h > 23 || m > 59 || (time.group(3) != null && Integer.parseInt(time.group(3)) > 59)) return List.of();
            String suffix = time.group(4) == null ? "" : time.group(4).replace(".", "").equals("AM") ? " A M" : " P M";
            String base = cardinal(h) + (m == 0 ? "" : m < 10 ? " OH " + cardinal(m) : " " + cardinal(m));
            if (time.group(3) != null) return List.of(base + " AND " + cardinal(Integer.parseInt(time.group(3))) + " SECONDS" + suffix);
            List<String> out = new ArrayList<>();
            out.add(base + suffix);
            if (m == 0) out.add(cardinal(h) + " O'CLOCK" + suffix);
            if (h >= 1 && h <= 12) {
                String next = cardinal(h == 12 ? 1 : h + 1);
                if (m == 15) out.add("QUARTER PAST " + cardinal(h) + suffix);
                if (m == 30) out.add("HALF PAST " + cardinal(h) + suffix);
                if (m == 45) out.add("QUARTER TO " + next + suffix);
            }
            return out;
        }
        Matcher ordinal = ORDINAL.matcher(s);
        if (ordinal.matches()) {
            try { return List.of(ordinal(Long.parseLong(ordinal.group(1)))); }
            catch (IllegalArgumentException ex) { return List.of(); }
        }
        if (NUMBER.matcher(s).matches()) return numeric(s, true);
        // Fractions/dates/ranges are ambiguous in both semantics and locale. Only bounded readings,
        // never pick a date interpretation merely from the slash. Unsupported forms stay reviewable.
        if (s.matches("\\d{1,4}/\\d{1,2}(?:/\\d{2,4})?")) {
            String[] p = s.split("/");
            int a = Integer.parseInt(p[0]), b = Integer.parseInt(p[1]);
            List<String> out = new ArrayList<>();
            if (p.length == 2) {
                if (b == 2) out.add(a == 1 ? "ONE HALF" : cardinal(a) + " HALVES");
                else if (b == 4) out.add(cardinal(a) + (a == 1 ? " QUARTER" : " QUARTERS"));
                else if (b > 0 && b <= 31) out.add(cardinal(a) + " " + ordinal(b) + (a == 1 ? "" : "S"));
            }
            String[] months = {"", "JANUARY", "FEBRUARY", "MARCH", "APRIL", "MAY", "JUNE", "JULY", "AUGUST", "SEPTEMBER", "OCTOBER", "NOVEMBER", "DECEMBER"};
            String year = p.length == 3 ? " " + cardinal(Long.parseLong(p[2])) : "";
            if (a >= 1 && a <= 12 && b >= 1 && b <= 31) out.add(months[a] + " " + ordinal(b) + year);
            if (b >= 1 && b <= 12 && a >= 1 && a <= 31) out.add("THE " + ordinal(a) + " OF " + months[b] + year);
            return out;
        }
        if (s.matches("\\d{1,6}[-–]\\d{1,6}")) {
            String[] p = s.split("[-–]");
            return List.of(cardinal(Long.parseLong(p[0])) + " TO " + cardinal(Long.parseLong(p[1])));
        }
        return null;
    }

    private static List<String> plain(String text) {
        if (text.isEmpty() || text.matches("[.,!?;:()\\[\\]\\\"]+")) return List.of();
        if (ABBREVIATIONS.containsKey(text)) return List.of(ABBREVIATIONS.get(text));
        if (text.equals("ST.")) return List.of("SAINT", "STREET");
        if (text.equals("NO.")) return List.of("NUMBER", "NO");
        if (text.matches("(?:[A-Z]\\.){2,}")) return List.of(text.replace(".", " ").strip());
        // Accents can be transliterated, but non-Latin scripts and mixed alphanumerics cannot be dropped.
        String ascii = Normalizer.normalize(text, Normalizer.Form.NFD).replaceAll("\\p{M}+", "")
                .replaceAll("[-–—/]", " ");
        if (!ascii.matches("[A-Z]+(?:'[A-Z]+)*(?: [A-Z]+(?:'[A-Z]+)*)*")) return List.of();
        return List.of(ascii);
    }

    private static List<String> numeric(String raw, boolean alternatives) {
        try {
            String s = raw.replace(",", "");
            String sign = s.startsWith("-") ? "MINUS " : s.startsWith("+") ? "PLUS " : "";
            s = s.replaceFirst("^[+-]", "");
            String[] parts = s.split("\\.");
            long n = Long.parseLong(parts[0]);
            if (n > 999_999_999L || s.length() > 20) return List.of();
            String base = sign + cardinal(n);
            if (parts.length == 2) return List.of(base + " POINT " + digits(parts[1], false));
            List<String> out = new ArrayList<>();
            out.add(base);
            if (alternatives && parts[0].length() > 1) {
                out.add(sign + digits(parts[0], false));
                if (parts[0].contains("0")) out.add(sign + digits(parts[0], true));
                if (n >= 1000 && n <= 2099 && n % 100 > 0) {
                    out.add(sign + cardinal(n / 100) + (n % 100 < 10 ? " OH " : " ") + cardinal(n % 100));
                }
            }
            return out;
        } catch (IllegalArgumentException ex) { return List.of(); }
    }

    private static List<String> money(String raw, String currency) {
        try {
            BigDecimal amount = new BigDecimal(raw);
            if (amount.scale() > 2 || amount.abs().compareTo(new BigDecimal("999999999")) > 0) return List.of();
            String unit = currency.equals("€") || currency.equals("EUR") ? "EURO"
                    : currency.equals("£") || currency.equals("GBP") ? "POUND"
                    : currency.equals("¥") || currency.equals("JPY") ? "YEN" : "DOLLAR";
            String minor = unit.equals("POUND") ? "PENNY" : "CENT";
            long major = amount.abs().longValue();
            int cents = amount.abs().remainder(BigDecimal.ONE).movePointRight(2).intValueExact();
            if (unit.equals("YEN") && cents != 0) return List.of();
            String prefix = amount.signum() < 0 ? "MINUS " : "";
            String whole = cardinal(major) + " " + unit + (major == 1 || unit.equals("YEN") ? "" : "S");
            if (cents == 0) return List.of(prefix + whole);
            String small = cardinal(cents) + " " + (minor.equals("PENNY") && cents != 1 ? "PENCE" : minor + (cents == 1 ? "" : "S"));
            List<String> out = new ArrayList<>();
            out.add(prefix + whole + " AND " + small);
            out.add(prefix + whole + " " + small);
            out.add(prefix + cardinal(major) + " " + cardinal(cents));
            out.add(prefix + whole + " " + cardinal(cents));
            if (major == 0) out.add(prefix + small);
            return out;
        } catch (IllegalArgumentException | ArithmeticException ex) { return List.of(); }
    }

    public static String cardinal(long n) {
        if (n < 0 || n > 999_999_999L) throw new IllegalArgumentException("Number outside supported English range");
        if (n < 20) return SMALL[(int)n];
        if (n < 100) return TENS[(int)(n / 10)] + (n % 10 == 0 ? "" : " " + cardinal(n % 10));
        if (n < 1000) return cardinal(n / 100) + " HUNDRED" + (n % 100 == 0 ? "" : " " + cardinal(n % 100));
        if (n < 1_000_000) return cardinal(n / 1000) + " THOUSAND" + (n % 1000 == 0 ? "" : " " + cardinal(n % 1000));
        return cardinal(n / 1_000_000) + " MILLION" + (n % 1_000_000 == 0 ? "" : " " + cardinal(n % 1_000_000));
    }

    private static String ordinal(long n) {
        String base = cardinal(n);
        int split = base.lastIndexOf(' ');
        String last = base.substring(split + 1);
        String ending = switch (last) {
            case "ONE" -> "FIRST"; case "TWO" -> "SECOND"; case "THREE" -> "THIRD";
            case "FIVE" -> "FIFTH"; case "EIGHT" -> "EIGHTH"; case "NINE" -> "NINTH"; case "TWELVE" -> "TWELFTH";
            default -> last.endsWith("Y") ? last.substring(0, last.length() - 1) + "IETH" : last + "TH";
        };
        return base.substring(0, split + 1) + ending;
    }

    private static String digits(String value, boolean oh) {
        List<String> out = new ArrayList<>();
        for (char c : value.toCharArray()) out.add(c == '0' && oh ? "OH" : SMALL[c - '0']);
        return String.join(" ", out);
    }

    private static List<String> distinct(List<String> readings) {
        Set<String> out = new LinkedHashSet<>();
        for (String reading : readings) if (reading != null && !reading.isBlank()) out.add(reading.strip().replaceAll("\\s+", " "));
        return List.copyOf(out);
    }
}
