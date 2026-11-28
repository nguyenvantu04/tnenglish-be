package com.example.tnenglish.shadowingservice.catalog;

import com.example.tnenglish.mediacore.MediaAudioPipeline;
import com.example.tnenglish.mediacore.MediaPipelineConfig;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

import java.nio.file.Path;

@Configuration
public class ShadowingMediaConfig {

    @Bean(destroyMethod = "close")
    public MediaAudioPipeline shadowingMediaAudioPipeline() {
        return new MediaAudioPipeline();
    }

    @Bean
    public MediaPipelineConfig shadowingMediaPipelineConfig(
            @Value("${app.shadowing.media.yt-dlp-path:yt-dlp}") String ytDlpPath,
            @Value("${app.shadowing.ffmpeg-path:ffmpeg}") String ffmpegPath,
            @Value("${app.shadowing.media.js-runtimes:deno}") String jsRuntimes,
            @Value("${app.shadowing.media.remote-components:ejs:github}") String remoteComponents,
            @Value("${app.shadowing.media.cookies-file:}") String cookiesFile,
            @Value("${app.shadowing.media.cookies-from-browser:}") String cookiesFromBrowser,
            @Value("${app.shadowing.media.proxy:}") String proxy,
            @Value("${app.shadowing.media.pot-provider-url:}") String potProviderUrl,
            @Value("${app.shadowing.media.player-clients:}") String playerClients,
            @Value("${app.shadowing.media.force-ipv4:true}") boolean forceIpv4,
            @Value("${app.shadowing.media.sleep-requests:1}") double sleepRequests,
            @Value("${app.shadowing.media.stt-api-url:https://api.groq.com/openai/v1/audio/transcriptions}") String sttUrl,
            @Value("${app.shadowing.groq-api-key:}") String sttApiKey,
            @Value("${app.shadowing.groq-model:whisper-large-v3-turbo}") String sttModel,
            @Value("${app.shadowing.media.forced-alignment-enabled:true}") boolean forcedAlignmentEnabled,
            @Value("${app.shadowing.media.forced-alignment-model:./models/wav2vec2-base-960h-quantized.onnx}") String modelPath,
            @Value("${app.shadowing.media.forced-alignment-auto-download:true}") boolean autoDownload) {
        return new MediaPipelineConfig(
                ytDlpPath,
                ffmpegPath,
                jsRuntimes,
                remoteComponents,
                cookiesFile,
                cookiesFromBrowser,
                proxy,
                potProviderUrl,
                playerClients,
                forceIpv4,
                sleepRequests,
                sttUrl,
                sttApiKey,
                sttModel,
                forcedAlignmentEnabled,
                Path.of(modelPath),
                autoDownload);
    }
}
