package com.example.tnenglish.speakingservice.realtime;

import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.stereotype.Component;

/** Media-plane settings. Never returned in operations/catalog APIs. */
@Component
@ConfigurationProperties(prefix = "app.speaking.webrtc")
public class WebRtcProperties {
    private com.example.tnenglish.common.ai.AiConnectionRegistry registry;
    @org.springframework.beans.factory.annotation.Autowired
    void useRegistry(com.example.tnenglish.common.ai.AiConnectionRegistry registry) { this.registry=registry; }
    private com.example.tnenglish.common.ai.AiConnectionRegistry.Provider shared() {
        return registry==null?null:registry.resolve("speaking.livekit");
    }
    private boolean enabled;
    private String url = "";
    private String apiKey = "";
    private String apiSecret = "";
    private String agentToken = "";
    private String agentName = "tnenglish-speaking";
    private String model = "";

    public boolean enabled() { return enabled; }
    public String url() { var p=shared();return p==null?url:p.baseUrl(); }
    public String apiKey() { var p=shared();return p==null?apiKey:p.apiKey(); }
    public String apiSecret() { var p=shared();return p==null?apiSecret:p.apiSecret(); }
    public String agentToken() { return agentToken; }
    public String agentName() { var p=shared();return p==null?agentName:p.agentName(); }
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
        return acceptedUrl(url())
                && notBlank(apiKey()) && notBlank(apiSecret()) && apiSecret().length() >= 32
                && notBlank(agentToken) && notBlank(agentName()) && agentToken.length() >= 32
                && ((registry!=null && registry.resolve("speaking.realtime")!=null)
                    || (notBlank(model) && model.length() <= 80));
    }

    /** TLS everywhere except a LiveKit dev server on this machine (Docker port bound to loopback). */
    static boolean acceptedUrl(String value) {
        if (value == null) return false;
        if (value.matches("wss://[^\\s]+")) return true;
        return value.matches("ws://(localhost|127\\.0\\.0\\.1)(:\\d{1,5})?/?");
    }

    private boolean notBlank(String value) { return value != null && !value.isBlank(); }
}
