import { type JobContext, ServerOptions, cli, defineAgent, voice, llm } from '@livekit/agents';
import * as google from '@livekit/agents-plugin-google';
import { fileURLToPath } from 'node:url';
import { BackendRejected, SpeakingBackend, diagnosticFailure, readBinding } from './backend.js';
import { LiveDiagnostics } from './live-diagnostics.js';

// No auto-discovery/default dispatch. Deployment must explicitly approve paid media use.
if (process.env.SPEAKING_AGENT_ENABLED !== 'true') throw new Error('Speaking agent is disabled');
for (const key of ['LIVEKIT_URL', 'LIVEKIT_API_KEY', 'LIVEKIT_API_SECRET', 'SPEAKING_AGENT_TOKEN']) {
  if (!process.env[key]) throw new Error(`Missing ${key}`);
}

console.warn(JSON.stringify({ component: 'speaking-diagnostic', event: 'worker_module_ready',
  diagnosticVersion: 4, at: new Date().toISOString() }));

export default defineAgent({
  entry: async (ctx: JobContext) => {
    const backend = new SpeakingBackend(readBinding(ctx.job.metadata));
    const authorized = await backend.context();
    backend.diagnostic('job_authorized', { diagnosticVersion: 4 });
    if (ctx.job.room?.name !== authorized.roomName) throw new Error('Room does not match authorized session');
    const remaining = Date.parse(authorized.deadlineAt) - Date.now();
    if (!Number.isFinite(remaining) || remaining <= 0 || remaining > 910_000) throw new Error('Invalid session deadline');
    const customBaseUrl = authorized.realtimeBaseUrl?.trim() ?? '';
    const explicitKey = authorized.realtimeApiKey?.trim();
    if (!explicitKey || !customBaseUrl) throw new Error('Missing authorized realtime configuration');
    const realtimeOpts: ConstructorParameters<typeof google.realtime.RealtimeModel>[0] = {
      apiKey: explicitKey,
      model: authorized.model,
      voice: authorized.voiceName,
      thinkingConfig: { thinkingBudget: 0 },
      realtimeInputConfig: {
        automaticActivityDetection: {
          startOfSpeechSensitivity: 'START_SENSITIVITY_HIGH' as never,
          prefixPaddingMs: 150,
          // Allow a learner's short thinking pause; adds up to 250ms versus the previous 550ms.
          silenceDurationMs: 800,
        },
      },
      inputAudioTranscription: {},
      outputAudioTranscription: {},
    };
    if (customBaseUrl && new URL(customBaseUrl).origin !== 'https://generativelanguage.googleapis.com') {
      realtimeOpts.httpOptions = { baseUrl: customBaseUrl };
    }
    const model = new google.realtime.RealtimeModel(realtimeOpts);
    const diagnostics = new LiveDiagnostics((event, fields) => backend.diagnostic(event, fields));
    diagnostics.attach(model);
    const session = new voice.AgentSession({
      llm: model,
      vad: null,
      turnHandling: { turnDetection: 'realtime_llm' },
    });
    const partner = new voice.Agent({ instructions: authorized.instructions });
    let currentQuestionId = authorized.currentQuestionId;
    let closed = false;
    let healthy = true;
    let checking = false;
    let pollPending = false;
    let started = false;
    let greetingComplete = false;
    let topicPromptRunning = false;
    let agentState = 'initializing';
    let userSpeechEndedAt = 0;
    let awaitingReply = false;
    let interval: ReturnType<typeof setInterval> | undefined;
    let deadline: ReturnType<typeof setTimeout> | undefined;
    let disconnectTimer: ReturnType<typeof setTimeout> | undefined;
    let joinTimer: ReturnType<typeof setTimeout> | undefined;
    let stopping: Promise<void> | undefined;
    let finalUserTurns = 0;
    let finalAssistantTurns = 0;
    let inputSegments = 0;
    let lastInputAt = 0;
    let lastCommitAt = 0;
    let lastSnapshotAt = Date.now();
    const jobStartedAt = Date.now();
    const encoder = new TextEncoder();
    const publishTurnSignal = (payload: {
      kind: 'turn_final' | 'turn_committed';
      correlationId: string;
      role?: 'USER' | 'ASSISTANT';
      text?: string;
      interrupted?: boolean;
    }) => {
      try {
        if (!ctx.room.isConnected || !ctx.room.localParticipant) return;
        void ctx.room.localParticipant.publishData(encoder.encode(JSON.stringify(payload)), {
          reliable: true,
          topic: 'tn.speaking.turn',
        }).catch(() => undefined);
      } catch {
        // Non-fatal UI hint channel; authoritative persistence uses backend.flush().
      }
    };
    // Persistent attributes survive late subscription. Coalesce changes while an ACK
    // is pending; signalling must neither block media nor grow an unbounded queue.
    let inputHealth: 'OK' | 'NO_TRANSCRIPT' = 'OK';
    let statusRevision = 1;
    let publishedRevision = 0;
    let publishingStatus = false;
    const publishInputStatus = () => {
      if (closed || publishingStatus || publishedRevision === statusRevision
        || !ctx.room.isConnected || !ctx.room.localParticipant) return;
      publishingStatus = true;
      const revision = statusRevision;
      let delivered = false;
      void ctx.room.localParticipant.setAttributes({
        'tn.speaking.inputEnabled': String(session.input.audioEnabled),
        'tn.speaking.inputHealth': inputHealth,
      }).then(() => {
        publishedRevision = revision;
        delivered = true;
      }).catch(() => backend.diagnostic('input_status_signal_failed')).finally(() => {
        publishingStatus = false;
        // Retry failures on the next owner tick, never in a tight signalling loop.
        if (delivered && statusRevision !== revision) publishInputStatus();
      });
    };
    const setInputGate = (enabled: boolean, phase: string) => {
      session.input.setAudioEnabled(enabled);
      if (!enabled) {
        diagnostics.checkInputProgress(false);
        inputHealth = 'OK';
        awaitingReply = false;
      }
      statusRevision++;
      backend.diagnostic('input_gate', { enabled, phase });
      publishInputStatus();
    };
    // Never reopen input while a timed-out, non-interruptible prompt is still playing.
    // Clearing losing timers also avoids retaining the job after successful playout.
    const waitForSpeech = async (handle: ReturnType<typeof session.generateReply>, timeoutMs: number) => {
      let timer: ReturnType<typeof setTimeout> | undefined;
      try {
        return await Promise.race([
          handle.waitForPlayout().then(() => true),
          new Promise<boolean>(resolve => { timer = setTimeout(() => resolve(false), timeoutMs); }),
        ]);
      } finally { clearTimeout(timer); }
    };
    const speakPrompt = async (text: string, phase: 'greeting' | 'topic_prompt') => {
      setInputGate(false, phase);
      let safeToListen = false;
      try {
        if (closed) return;
        const handle = session.generateReply({
          instructions: `Say ONLY this exact ${phase === 'greeting' ? 'greeting' : 'topic question'} word-for-word and nothing else, then wait silently for the learner: ${JSON.stringify(text)}`,
          allowInterruptions: false,
        });
        if (!await waitForSpeech(handle, 10_000)) {
          backend.diagnostic('prompt_playout_timeout', { phase });
          handle.interrupt(true);
          if (!await waitForSpeech(handle, 1000)) throw new Error('Prompt did not stop');
        }
        safeToListen = true;
        if (!closed) await new Promise<void>(resolve => setTimeout(resolve, 250));
      } finally {
        // A failed cancellation stays gated until the caller tears the session down.
        if (!closed && safeToListen) setInputGate(true, `${phase}_done`);
      }
    };
    const stop = (reason: string): Promise<void> => {
      if (stopping) return stopping;
      closed = true;
      backend.diagnostic('stop_requested', { reason, healthy, started,
        elapsedMs: Date.now() - jobStartedAt, finalUserTurns, finalAssistantTurns, inputSegments });
      clearInterval(interval); clearTimeout(deadline); clearTimeout(disconnectTimer); clearTimeout(joinTimer);
      // One shared teardown promise: shutdown must await final transcript delivery too.
      stopping = (async () => {
        try { await session.close(); }
        catch (error) {
          healthy = false;
          backend.diagnostic('session_close_failed', diagnosticFailure(error));
        }
        finally {
          let closeError: unknown;
          try { await backend.close(healthy); }
          catch (error) {
            closeError = error;
            backend.diagnostic('delivery_close_failed', diagnosticFailure(error));
          }
          backend.diagnostic('room_cleanup', { healthy });
          try { await ctx.deleteRoom(authorized.roomName); }
          finally { ctx.shutdown('speaking-media-ended'); }
          if (closeError !== undefined) return Promise.reject(closeError);
        }
      })();
      return stopping;
    };
    ctx.addShutdownCallback(async () => {
      clearInterval(interval); clearTimeout(deadline);
      if (!closed) healthy = false;
      await stop('job_shutdown');
    });
    session.on(voice.AgentSessionEventTypes.MetricsCollected, event => {
      const metrics = event.metrics;
      if (metrics.type !== 'realtime_model_metrics') return;
      backend.diagnostic('provider_response_metrics', {
        durationMs: Number.isFinite(metrics.durationMs) ? Math.round(metrics.durationMs) : null,
        ttftMs: Number.isFinite(metrics.ttftMs) ? Math.round(metrics.ttftMs) : null,
        cancelled: metrics.cancelled,
      });
    });
    session.on(voice.AgentSessionEventTypes.UserInputTranscribed, event => {
      inputSegments++;
      lastInputAt = Date.now();
      if (event.isFinal) backend.diagnostic('input_transcription_final');
    });
    session.on(voice.AgentSessionEventTypes.UserStateChanged, event => {
      backend.diagnostic('user_state', { state: event.newState, inputEnabled: session.input.audioEnabled });
      if (event.newState === 'speaking') awaitingReply = false;
      if (event.oldState === 'speaking' && event.newState !== 'speaking' && session.input.audioEnabled) {
        userSpeechEndedAt = Date.now();
        awaitingReply = true;
      }
    });
    session.on(voice.AgentSessionEventTypes.AgentStateChanged, event => {
      agentState = event.newState;
      backend.diagnostic('agent_state', { state: event.newState });
      if (event.newState === 'speaking' && awaitingReply) {
        backend.diagnostic('speech_end_to_agent_playout', { elapsedMs: Date.now() - userSpeechEndedAt });
        // SDK speaking state, NOT a measurement of sound reaching the browser speakers.
        awaitingReply = false;
      }
    });
    session.on(voice.AgentSessionEventTypes.UserTranscriptionTimeout, () => {
      backend.diagnostic('input_transcription_timeout');
    });
    session.on(voice.AgentSessionEventTypes.ConversationItemAdded, event => {
      if (!(event.item instanceof llm.ChatMessage)) return;
      if (event.item.role !== 'user' && event.item.role !== 'assistant') return;
      const text = event.item.textContent;
      if (!text) return;
      lastCommitAt = Date.now();
      if (event.item.role === 'user') finalUserTurns++;
      else finalAssistantTurns++;
      backend.diagnostic('conversation_item', { role: event.item.role,
        interrupted: Boolean(event.item.interrupted), finalUserTurns, finalAssistantTurns });
      try {
        const role = event.item.role === 'user' ? 'USER' : 'ASSISTANT';
        const interrupted = role === 'ASSISTANT' && Boolean(event.item.interrupted);
        let eventType = 'ASSISTANT_TRANSCRIPT_FINAL';
        if (role === 'USER') eventType = 'USER_TRANSCRIPT_FINAL';
        else if (interrupted) eventType = 'ASSISTANT_INTERRUPTED';
        const correlationId = backend.enqueue(eventType, text);
        if (correlationId) {
          publishTurnSignal({ kind: 'turn_final', correlationId, role, text, interrupted });
        }
        void backend.flush().then(async () => {
          if (backend.hasPending()) await backend.flush();
          if (correlationId) publishTurnSignal({ kind: 'turn_committed', correlationId });
        }).catch(error => {
          backend.diagnostic('delivery_failed', diagnosticFailure(error));
          healthy = false; void stop('delivery_failed').catch(() => ctx.shutdown('owner-unavailable'));
        });
      } catch (error) {
        backend.diagnostic('enqueue_failed', diagnosticFailure(error));
        healthy = false; void stop('transcript_limit').catch(() => ctx.shutdown('transcript-limit'));
      }
    });
    session.on(voice.AgentSessionEventTypes.Error, event => {
      backend.diagnostic('provider_error', { recoverable: event.error.recoverable,
        ...diagnosticFailure('error' in event.error ? event.error.error : undefined) });
      healthy = false; void stop('provider_error').catch(() => ctx.shutdown('provider-error'));
    });
    session.on(voice.AgentSessionEventTypes.Close, event => {
      // SDK/plugin close reason strings can contain arbitrary provider data. Log only known categories.
      const reason = ['error', 'job_shutdown', 'participant_disconnected', 'user_initiated'].includes(event.reason)
        ? event.reason : 'other';
      backend.diagnostic('session_closed', { reason, teardownInProgress: closed });
      if (!closed) { healthy = false; void stop('provider_closed').catch(() => ctx.shutdown('provider-closed')); }
    });
    const pollOwner = (urgent = false) => {
      if (closed) return;
      if (checking) {
        if (urgent) pollPending = true;
        return;
      }
      checking = true;
      void backend.context().then(async context => {
        if (closed) return;
        // A topic change must not overlap the startup greeting or reopen its mic gate.
        if (started && greetingComplete && !topicPromptRunning && context.currentQuestionId !== currentQuestionId) {
          topicPromptRunning = true;
          // Keep ownership polling independent of playout; a long prompt must not
          // postpone finish/revocation checks. Only one prompt task may run at once.
          void (async () => {
            await partner.updateInstructions(context.instructions);
            if (closed) return;
            currentQuestionId = context.currentQuestionId;
            if (context.opening?.trim()) await speakPrompt(context.opening, 'topic_prompt');
          })().catch(error => {
            if (closed) return;
            backend.diagnostic('topic_prompt_failed', diagnosticFailure(error));
            healthy = false;
            return stop('topic_prompt_failed');
          }).catch(() => ctx.shutdown('topic-prompt-failed')).finally(() => { topicPromptRunning = false; });
        }
        // The delivery path is single-flight; don't hold up ownership checks behind it.
        void backend.flush().catch(error => {
          if (closed) return;
          backend.diagnostic('delivery_failed', diagnosticFailure(error));
          healthy = false;
          return stop('delivery_failed');
        }).catch(() => ctx.shutdown('owner-unavailable'));
      }).catch(error => {
        const revoked = error instanceof BackendRejected && error.status === 409;
        backend.diagnostic('owner_poll_failed', diagnosticFailure(error));
        if (!revoked) healthy = false;
        return stop(revoked ? 'session_revoked' : 'owner_poll_failed');
      }).catch(() => ctx.shutdown('owner-unavailable')).finally(() => {
        checking = false;
        if (pollPending && !closed) {
          pollPending = false;
          pollOwner();
        }
      });
    };
    // Bound orphaned jobs even when the browser disappears without calling finish/fallback.
    ctx.room.on('participantDisconnected', participant => {
      if (participant.identity !== authorized.participantIdentity || closed) return;
      backend.diagnostic('learner_disconnected');
      clearTimeout(disconnectTimer);
      disconnectTimer = setTimeout(() => { healthy = false; void stop('learner_left').catch(() => ctx.shutdown('learner-left')); }, 5000);
      // Immediately check whether the owner already moved session to FINISHING/FALLBACK.
      pollOwner(true);
    });
    ctx.room.on('participantConnected', participant => {
      if (participant.identity === authorized.participantIdentity) {
        backend.diagnostic('learner_connected');
        clearTimeout(disconnectTimer);
        disconnectTimer = undefined;
      }
    });
    // Business owner is polled, not browser echoes. Finish/delete/fallback/config disable revokes media.
    interval = setInterval(() => {
      if (closed) return;
      const learner = ctx.room.remoteParticipants.get(authorized.participantIdentity);
      const learnerMic = learner ? [...learner.trackPublications.values()]
        .some(publication => publication.mimeType?.startsWith('audio/') && publication.muted === false) : false;
      const nextInputHealth = diagnostics.checkInputProgress(started && session.input.audioEnabled
        && learnerMic && (agentState === 'listening' || agentState === 'thinking'));
      if (nextInputHealth !== inputHealth) {
        inputHealth = nextInputHealth;
        statusRevision++;
      }
      publishInputStatus();
      if (Date.now() - lastSnapshotAt >= 5000) {
        lastSnapshotAt = Date.now();
        diagnostics.snapshot();
        backend.diagnostic('media_snapshot', { started, checking, inputEnabled: session.input.audioEnabled,
          learnerPresent: ctx.room.remoteParticipants.has(authorized.participantIdentity), inputSegments,
          finalUserTurns, finalAssistantTurns,
          sinceInputMs: lastInputAt ? Date.now() - lastInputAt : null,
          sinceCommitMs: lastCommitAt ? Date.now() - lastCommitAt : null });
      }
      if (started && !ctx.room.remoteParticipants.has(authorized.participantIdentity) && !disconnectTimer) {
        backend.diagnostic('learner_missing');
        disconnectTimer = setTimeout(() => { healthy = false; void stop('learner_missing').catch(() => ctx.shutdown('learner-left')); }, 5000);
      }
      pollOwner();
    }, 2000);
    deadline = setTimeout(() => { void stop('deadline').catch(() => ctx.shutdown('deadline')); }, remaining);
    joinTimer = setTimeout(() => { healthy = false; void stop('join_timeout').catch(() => ctx.shutdown('join-timeout')); }, 20000);
    try {
      await ctx.connect();
      if (closed) { await ctx.room.disconnect(); return; }
      setInputGate(false, 'startup');
      await session.start({
        agent: partner,
        room: ctx.room,
        // Match Gemini's native input format at the RTC boundary; avoid a second 24k→16k resampler.
        inputOptions: { participantIdentity: authorized.participantIdentity,
          audioSampleRate: 16000, audioNumChannels: 1 },
        outputOptions: { syncTranscription: true },
        record: false,
      });
      if (closed) { await session.close(); return; }
      await ctx.waitForParticipant(authorized.participantIdentity);
      clearTimeout(joinTimer);
      if (closed) { await session.close(); return; }
      started = true;
      backend.diagnostic('media_started', { elapsedMs: Date.now() - jobStartedAt });
      // The SYSTEM opening is already pinned in Java. Hold mic input until greeting playout finishes to prevent room echo triggering a second AI turn.
      if (authorized.opening?.trim()) {
        await speakPrompt(authorized.opening, 'greeting');
      } else {
        setInputGate(true, 'resume');
      }
      greetingComplete = !closed;
    } catch (error) {
      backend.diagnostic('startup_failed', diagnosticFailure(error));
      healthy = false;
      await stop('startup_failed');
    }
  },
});

cli.runApp(new ServerOptions({
  agent: fileURLToPath(import.meta.url),
  agentName: process.env.SPEAKING_AGENT_NAME ?? 'tnenglish-speaking',
  logLevel: 'warn',
}));
