package com.example.tnenglish.common.ai;

import com.example.tnenglish.aicore.llm.*;
import com.example.tnenglish.aicore.core.AiProviderException;
import java.net.http.HttpTimeoutException;

/** Observe logical provider calls only; no prompt, response, endpoint, key or learner identifier is recorded. */
public final class MonitoredLlmPort implements LlmPort {
    private final LlmPort delegate;
    private final AiRuntimeMonitor monitor;
    private final String task;
    private final java.util.function.Supplier<String> attribution;
    public MonitoredLlmPort(LlmPort delegate, AiRuntimeMonitor monitor, String task) {
        this(delegate, monitor, task, null);
    }
    public MonitoredLlmPort(LlmPort delegate, AiRuntimeMonitor monitor, String task,
                            java.util.function.Supplier<String> attribution) {
        this.delegate=delegate; this.monitor=monitor; this.task=task; this.attribution=attribution;
    }
    @Override public LlmResponse complete(LlmConfig config, LlmRequest request) {
        if (attribution != null) return monitor.call(task, attribution.get(),
                () -> delegate.complete(config, request), MonitoredLlmPort::classify);
        return monitor.call(task, () -> delegate.complete(config, request), MonitoredLlmPort::classify);
    }
    private static String classify(RuntimeException error) {
        if (error instanceof AiProviderException provider) {
            if (provider.httpStatus()==401 || provider.httpStatus()==403) return "AUTH_FAILED";
            if (provider.httpStatus()==429) return "RATE_LIMITED";
            if (provider.code().name().equals("INVALID_RESPONSE")) return "INVALID_RESPONSE";
        }
        Throwable cause=error;
        for(int i=0;i<8 && cause!=null;i++,cause=cause.getCause()) {
            if(cause instanceof HttpTimeoutException) return "TIMEOUT";
        }
        return "PROVIDER_ERROR";
    }
}
