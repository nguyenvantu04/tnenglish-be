package com.example.tnenglish.dictationworker.dto.response;

/**
 * Mốc thời gian của MỘT TỪ trong câu, đã căn chỉnh theo chỉ số từ.
 * <p>Cho phép giao diện tua đến đúng từ mà người học bấm vào (ví dụ bấm vào
 * một từ gõ sai để nghe lại chính từ đó trong audio).
 *
 * @param index vị trí của từ trong danh sách từ đã chuẩn hoá của câu (0-based).
 * @param word  từ đã chuẩn hoá (lowercase, bỏ dấu câu).
 * @param start thời điểm bắt đầu (giây).
 * @param end   thời điểm kết thúc (giây).
 */
public record WordTimingResponse(
        Integer index,
        String word,
        Double start,
        Double end
) {
}
