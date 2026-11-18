package com.example.tnenglish.vocabularyservice.wordlist.domain;

import java.util.Locale;
import java.util.regex.Pattern;

/**
 * Chuẩn hoá từ người học bôi đen/nhập tay để chống trùng trong sổ từ.
 * "  Hello, " / "hello" / "HELLO!" cùng ra "hello". Giữ dấu nháy/gạch nối bên trong (don't, well-known).
 */
public final class WordNormalizer {
    public static final int MAX_LENGTH = 100;
    private static final Pattern EDGE_PUNCTUATION =
            Pattern.compile("^[^\\p{L}\\p{N}]+|[^\\p{L}\\p{N}]+$");
    private static final Pattern WHITESPACE = Pattern.compile("\\s+");
    private static final Pattern CURLY_APOSTROPHE = Pattern.compile("[\u2018\u2019\u02BC]");

    private WordNormalizer() {
    }

    /** Dạng hiển thị: bỏ dấu câu hai đầu, gộp khoảng trắng, giữ hoa/thường. Trả về chuỗi rỗng nếu không còn chữ. */
    public static String display(String raw) {
        if (raw == null) {
            return "";
        }
        String text = CURLY_APOSTROPHE.matcher(raw).replaceAll("'");
        text = WHITESPACE.matcher(text.strip()).replaceAll(" ");
        return EDGE_PUNCTUATION.matcher(text).replaceAll("");
    }

    /** Khoá so khớp: dạng hiển thị viết thường. */
    public static String normalize(String raw) {
        return display(raw).toLowerCase(Locale.ROOT);
    }
}
