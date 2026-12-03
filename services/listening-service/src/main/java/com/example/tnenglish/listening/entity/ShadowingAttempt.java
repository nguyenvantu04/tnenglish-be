package com.example.tnenglish.listening.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Index;
import jakarta.persistence.Table;
import lombok.AccessLevel;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;
import lombok.experimental.FieldDefaults;
import org.hibernate.annotations.CreationTimestamp;
import org.hibernate.annotations.UpdateTimestamp;

import java.time.Instant;

/**
 * Một lần người dùng ghi âm shadowing + kết quả chấm điểm phát âm.
 *
 * <p>Theo nguyên tắc microservice: KHÔNG có FK chéo tới bảng của api
 * ({@code users}, {@code dictation_sentences}) — chỉ lưu ID thuần.
 * Transcript câu lấy qua REST từ api lúc submit và nhúng vào message chấm điểm,
 * không lưu trùng ở đây.
 */
@Entity
@Table(
        name = "shadowing_attempts", schema = "shadowing",
        indexes = {
                @Index(name = "IX_shadowing_attempts_user_sentence", columnList = "user_id, sentence_id"),
                @Index(name = "IX_shadowing_attempts_status_created", columnList = "status, created_at")
        }
)
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
@FieldDefaults(level = AccessLevel.PRIVATE)
public class ShadowingAttempt {

    /** Trạng thái vòng đời: PENDING → COMPLETED | FAILED. */
    public static final String STATUS_PENDING = "PENDING";
    public static final String STATUS_COMPLETED = "COMPLETED";
    public static final String STATUS_FAILED = "FAILED";

    /** Engine chấm: azure | whisper. */
    public static final String SCORER_AZURE = "azure";
    public static final String SCORER_WHISPER = "whisper";

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    Long id;

    /** ID người dùng (khớp users.id của api) — tham chiếu thuần giữa service. */
    @Column(name = "user_id", nullable = false, length = 36)
    String userId;

    /** ID bài thuộc shadowing_lessons; ID chuyển đổi ban đầu được giữ nguyên. */
    @Column(name = "lesson_id", nullable = false)
    Long lessonId;

    /** ID câu thuộc shadowing_sentences, kể cả câu đã lưu trữ để bảo toàn lịch sử. */
    @Column(name = "sentence_id", nullable = false)
    Long sentenceId;

    /**
     * Đường dẫn phát file: /shadowing/audio/{fileName}.
     * NULL sau khi chấm xong — pipeline xóa file ghi âm, history chỉ giữ điểm số.
     */
    @Column(name = "audio_url", length = 500)
    String audioUrl;

    /** Content-Type bản ghi gốc từ MediaRecorder (audio/webm, audio/mp4...). */
    @Column(name = "mime_type", length = 100)
    String mimeType;

    /** Thời lượng bản ghi (mili-giây). */
    @Column(name = "duration_ms")
    Integer durationMs;

    /** PENDING | COMPLETED | FAILED. */
    @Column(nullable = false, length = 20)
    String status;

    /** azure | whisper — FE hiển thị mức chi tiết feedback tương ứng. */
    @Column(length = 20)
    String scorer;

    /** Điểm phát âm tổng hợp 0-100 (Azure: AccuracyScore; Whisper: F1 so khớp từ). */
    @Column(name = "accuracy_score")
    Double accuracyScore;

    /** Điểm trôi chảy 0-100 (chỉ Azure). */
    @Column(name = "fluency_score")
    Double fluencyScore;

    /** Điểm đầy đủ nội dung 0-100, phát hiện bỏ sót từ (chỉ Azure). */
    @Column(name = "completeness_score")
    Double completenessScore;

    /** Điểm ngữ điệu 0-100 (chỉ Azure). */
    @Column(name = "prosody_score")
    Double prosodyScore;

    /** Whisper transcribe được từ bản ghi (fallback path lưu lại để đối chiếu). */
    @Column(name = "transcribed_text", length = 2000)
    String transcribedText;

    /** JSON chi tiết từng từ + phoneme, cấu trúc {@code ShadowingWordDetails}. */
    @Column(name = "word_details", columnDefinition = "NVARCHAR(MAX)")
    String wordDetails;

    /** Lý do chấm thất bại khi status = FAILED. */
    @Column(name = "error_message", length = 500)
    String errorMessage;

    @CreationTimestamp
    @Column(name = "created_at", updatable = false)
    Instant createdAt;

    /** Thời điểm chấm xong — NULL khi còn PENDING. */
    @Column(name = "scored_at")
    Instant scoredAt;

    @UpdateTimestamp
    @Column(name = "updated_at")
    Instant updatedAt;
}
