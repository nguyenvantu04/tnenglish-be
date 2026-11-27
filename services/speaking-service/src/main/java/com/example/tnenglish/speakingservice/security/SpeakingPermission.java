package com.example.tnenglish.speakingservice.security;

public enum SpeakingPermission {
    CONTENT_WRITE("speaking.content.write", "ROLE_SPEAKING_EDITOR"),
    PUBLISH("speaking.publish", "ROLE_SPEAKING_PUBLISHER"),
    OPS_READ("speaking.ops.read", "ROLE_SPEAKING_OPS"),
    OPS_MANAGE("speaking.ops.manage", "ROLE_SPEAKING_OPS_MANAGER");

    private final String code;
    private final String roleAuthority;

    SpeakingPermission(String code, String roleAuthority) {
        this.code = code;
        this.roleAuthority = roleAuthority;
    }

    public String code() { return code; }
    public String roleAuthority() { return roleAuthority; }
}
