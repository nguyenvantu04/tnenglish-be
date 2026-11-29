package com.example.tnenglish.speakingservice.operations;

import com.example.tnenglish.common.ai.*;
import org.springframework.stereotype.Service;
import org.springframework.http.HttpStatus;
import org.springframework.web.server.ResponseStatusException;

/** No cross-database reads. A policy applies only to its exact assigned immutable provider. */
@Service
public class SpeakingVoicePolicies {
    private final AiConnectionRegistry registry;
    public SpeakingVoicePolicies(AiConnectionRegistry registry){this.registry=registry;}
    public AiVoicePolicy policy(String task) {
        if(!registry.enabled()) return AiVoicePolicy.legacy();
        var owner=registry.ownerClient();
        if(owner==null) throw unavailable();
        // Coherent voice policy within one HTTP operation, never a lifetime cache.
        var request=org.springframework.web.context.request.RequestContextHolder.getRequestAttributes();
        String key=SpeakingVoicePolicies.class.getName()+":"+task;
        Object cached=request==null?null:request.getAttribute(key,0);
        var p=cached instanceof AiVoicePolicy policy?policy:owner.voicePolicy(task);
        if(request!=null && cached==null) request.setAttribute(key,p,0);
        if(p.managed()) {
            var selected=registry.resolve(task);
            if(selected==null || !p.connectionId().equalsIgnoreCase(selected.versionId()) || p.voices().isEmpty()
                    || p.voices().stream().noneMatch(v->v.id().equals(p.defaultVoice()))) throw unavailable();
        }
        return p;
    }
    public byte[] sample(String task,String voice){return registry.ownerClient().voiceSample(task,voice);}
    private static ResponseStatusException unavailable(){return new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE,"VOICE_POLICY_UNAVAILABLE");}
}
