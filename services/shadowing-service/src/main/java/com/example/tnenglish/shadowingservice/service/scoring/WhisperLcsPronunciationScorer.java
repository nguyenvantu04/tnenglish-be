package com.example.tnenglish.shadowingservice.service.scoring;

import com.example.tnenglish.shadowingservice.dto.ShadowingWordDetails;
import com.example.tnenglish.shadowingservice.entity.ShadowingAttempt;
import com.example.tnenglish.shadowingservice.rabbitmq.ShadowingScoringMessage;
import com.example.tnenglish.shadowingservice.service.GroqWhisperClient;
import com.example.tnenglish.shadowingservice.service.LcsWordScorer;
import org.springframework.stereotype.Component;

import java.nio.file.Path;
import java.util.Locale;

/** Strategy chấm đối chiếu từ cơ bản: nhận dạng bằng Whisper STT và so khớp LCS với câu gốc. */
@Component
public class WhisperLcsPronunciationScorer implements PronunciationScorer {

    private final GroqWhisperClient groqWhisperClient;
    private final LcsWordScorer lcsWordScorer;

    public WhisperLcsPronunciationScorer(GroqWhisperClient groqWhisperClient, LcsWordScorer lcsWordScorer) {
        this.groqWhisperClient = groqWhisperClient;
        this.lcsWordScorer = lcsWordScorer;
    }

    @Override
    public String engineKey() {
        return ShadowingAttempt.SCORER_WHISPER;
    }

    @Override
    public boolean isAvailable() {
        return groqWhisperClient.isConfigured();
    }

    @Override
    public boolean requiresPremium() {
        return false;
    }

    @Override
    public ShadowingWordDetails score(
            ShadowingAttempt attempt,
            ShadowingScoringMessage message,
            Path originalAudio,
            Path playableAudio) throws Exception {
        String mimeType = mimeForAudioFile(playableAudio);
        String spokenText = groqWhisperClient.transcribe(playableAudio, mimeType);
        LcsWordScorer.ScoreResult score = lcsWordScorer.score(spokenText, message.transcript());

        attempt.setScorer(ShadowingAttempt.SCORER_WHISPER);
        attempt.setAccuracyScore(score.accuracy());
        attempt.setFluencyScore(null);
        attempt.setCompletenessScore(null);
        attempt.setProsodyScore(null);
        attempt.setTranscribedText(abbreviate(spokenText));
        return new ShadowingWordDetails(
                ShadowingAttempt.SCORER_WHISPER,
                lcsWordScorer.toWordDetails(score.diffs()));
    }

    private static String mimeForAudioFile(Path file) {
        String name = file.getFileName().toString().toLowerCase(Locale.ROOT);
        if (name.endsWith(".mp3")) return "audio/mpeg";
        if (name.endsWith(".wav")) return "audio/wav";
        if (name.endsWith(".m4a") || name.endsWith(".mp4")) return "audio/mp4";
        if (name.endsWith(".ogg")) return "audio/ogg";
        return "audio/webm";
    }

    private static String abbreviate(String s) {
        if (s == null) return null;
        return s.length() > 450 ? s.substring(0, 450) : s;
    }
}
