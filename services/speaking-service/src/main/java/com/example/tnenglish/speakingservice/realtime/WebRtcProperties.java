package com.example.tnenglish.speakingservice.realtime;

import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.stereotype.Component;

/** Media-plane settings. Never returned in operations/catalog APIs. */
@Component
@ConfigurationProperties(prefix = "app.speaking.webrtc")
public class WebRtcProperties {
    private boolean enabled;
    private String url = "";
    private String apiKey = "";
    private String apiSecret = "";
    private String agentToken = "";
    private String agentName = "tnenglish-speaking";
    private String model = "";

    public boolean enabled() { return enabled; }
    public String url() { return url; }
    public String apiKey() { return apiKey; }
    public String apiSecret() { return apiSecret; }
    public String agentToken() { return agentToken; }
    public String agentName() { return agentName; }
    public String model() { return model; }
    public void setEnabled(boolean value) { enabled = value; }
    public void setUrl(String value) { url = value; }
    public void setApiKey(String value) { apiKey = value; }
    public void setApiSecret(String value) { apiSecret = value; }
    public void setAgentToken(String value) { agentToken = value; }
    public void setAgentName(String value) { agentName = value; }
    public void setModel(String value) { model = value; }

    public boolean configured() {
        return enabled && credentialsConfigured();
    }

    public boolean credentialsConfigured() {
        return acceptedUrl(url)
                && notBlank(apiKey) && notBlank(apiSecret) && apiSecret.length() >= 32
                && notBlank(agentToken) && notBlank(agentName) && agentToken.length() >= 32
                && notBlank(model) && model.length() <= 80;
    }

    /** TLS everywhere except a LiveKit dev server on this machine (Docker port bound to loopback). */
    static boolean acceptedUrl(String value) {
        if (value == null) return false;
        if (value.matches("wss://[^\\s]+")) return true;
        return value.matches("ws://(localhost|127\\.0\\.0\\.1)(:\\d{1,5})?/?");
    }

    private boolean notBlank(String value) { return value != null && !value.isBlank(); }
}
