package com.example.tnenglish.dictationworker.service;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;
import java.util.List;
import static org.assertj.core.api.Assertions.*;

class DictationExpressionSplitTest {
    @ParameterizedTest
    @CsvSource(delimiter='|',value={"The total price is US $|10 today.","The weight is 5|kg today.","We shall meet at 10 :|30 PM tomorrow."})
    void cueBuilderProtectsExpressionAcrossNaturalPause(String left,String right) {
        var service=new MediaProcessingService("target/test-uploads","yt-dlp","ffmpeg","","whisper-large-v3-turbo");
        var result=service.cuesToSentenceDrafts(List.of(new MediaProcessingService.SubtitleCue(0,2,left),
                new MediaProcessingService.SubtitleCue(4,6,right)),true);
        assertThat(result).extracting(MediaProcessingService.SentenceDraft::transcript).containsExactly(left+" "+right);
    }
    @Test void regularSentenceBoundariesStillSplit() {
        var service=new MediaProcessingService("target/test-uploads","yt-dlp","ffmpeg","","whisper-large-v3-turbo");
        assertThat(service.cuesToSentenceDrafts(List.of(new MediaProcessingService.SubtitleCue(0,2,"The price is ten dollars."),
                new MediaProcessingService.SubtitleCue(4,6,"Next item.")),true)).hasSize(2);
    }
}
