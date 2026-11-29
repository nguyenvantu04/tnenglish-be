package com.example.tnenglish.shadowingservice.service.scoring;

import com.example.tnenglish.shadowingservice.dto.ShadowingWordDetails;
import com.example.tnenglish.shadowingservice.entity.ShadowingAttempt;
import com.example.tnenglish.shadowingservice.rabbitmq.ShadowingScoringMessage;

import java.nio.file.Path;

/**
 * Strategy chấm phát âm cho Shadowing (Azure IPA chuyên sâu, Whisper + LCS cơ bản, hoặc engine mới về sau).
 */
public interface PronunciationScorer {

    /** Mã định danh engine ("azure", "whisper"...). */
    String engineKey();

    /** Engine có đang đủ cấu hình để chạy hay không. */
    boolean isAvailable();

    /** Engine có yêu cầu quyền Premium hay không. */
    boolean requiresPremium();

    /** Chấm điểm một lần đọc, cập nhật trường điểm lên {@code attempt} và trả về chi tiết từ/âm vị. */
    ShadowingWordDetails score(
            ShadowingAttempt attempt,
            ShadowingScoringMessage message,
            Path originalAudio,
            Path playableAudio) throws Exception;
}
