import { llm } from '@livekit/agents';
import type * as google from '@livekit/agents-plugin-google';
import { LiveInputTransport } from './live-input-transport.js';

type Log = (event: string, fields: Record<string, string | number | boolean | null>) => void;

/** Passive metadata only. Never retain audio, transcript, provider payloads or credentials. */
export class LiveDiagnostics {
  private frames = 0;
  private audioMs = 0;
  private lastFrameAt = 0;
  private maxFrameGapMs = 0;
  private lastEnergyAt = 0;
  private peakRms = 0;
  private lastSnapshotAt = Date.now();
  private previousFrames = 0;
  private previousAudioMs = 0;
  private firstPartialAt = new Map<string, number>();
  private realtimeSession = 0;
  private inspectTransport?: () => void;
  private inputRate = 0;
  private inputChannels = 0;
  private mismatchedFrames = 0;
  private transport?: LiveInputTransport;
  private lastTranscriptAt = Date.now();
  private inputExpectedSince = 0;
  private readonly energySamples: number[] = [];
  private inputHealth: 'OK' | 'NO_TRANSCRIPT' = 'OK';
  private stalledTranscriptAt = 0;

  constructor(private readonly log: Log) {}

  /** Observe the public plugin boundary; pushAudio is NOT acknowledgement of a WebSocket send. */
  attach(model: google.realtime.RealtimeModel): void {
    const create = model.session.bind(model);
    model.session = (options) => {
      const session = create(options);
      const sessionNumber = ++this.realtimeSession;
      const transport = new LiveInputTransport();
      transport.attach(session);
      this.transport = transport;
      this.lastTranscriptAt = Date.now();
      this.log('realtime_session_created', { sessionNumber, inputContractVersion: 3 });
      // Read-only, version-specific metadata. Never change queues, sockets or SDK methods.
      this.inspectTransport = () => {
        // SAFETY: SDK 1.10.1 uses ordinary properties for these internals; all fields are optional,
        // shape-checked before use, metadata-only, and guarded by snapshot's try/catch.
        const internals = session as unknown as {
          messageChannel?: { items?: Array<{ type?: string; value?: { audio?: { data?: string } } }> };
          activeSession?: { conn?: { ws?: { bufferedAmount?: number; readyState?: number } } };
        };
        const items = internals.messageChannel?.items;
        const socket = internals.activeSession?.conn?.ws;
        let queuedBytes = 0;
        if (Array.isArray(items)) {
          for (const item of items.slice(0, 2000)) {
            const data = item.type === 'realtime_input' ? item.value?.audio?.data : undefined;
            if (typeof data === 'string') {
              const padding = data.endsWith('==') ? 2 : data.endsWith('=') ? 1 : 0;
              queuedBytes += Math.max(0, Math.floor(data.length * 3 / 4) - padding);
            }
          }
        }
        this.log('plugin_transport_snapshot', { sessionNumber,
          queueObservable: Array.isArray(items),
          queueItems: Array.isArray(items) ? items.length : null,
          queueScanTruncated: Array.isArray(items) && items.length > 2000,
          // Plugin 1.10.1 converts to mono PCM16 at 16kHz before enqueueing.
          queuedAudioMs16k: Array.isArray(items) ? Math.round(queuedBytes / 32) : null,
          socketBufferedBytes: typeof socket?.bufferedAmount === 'number' ? socket.bufferedAmount : null,
          socketReadyState: typeof socket?.readyState === 'number' ? socket.readyState : null });
      };
      const push = session.pushAudio.bind(session);
      session.pushAudio = (frame) => {
        push(frame);
        try { this.input(frame); } catch { /* Observability must not change media delivery. */ }
      };
      session.on('generation_created', () => {
        this.log('provider_generation_created', { sessionNumber,
          sinceEnergyMs: this.lastEnergyAt ? Date.now() - this.lastEnergyAt : null });
      });
      session.on('input_audio_transcription_completed', (event: llm.InputTranscriptionCompleted) => {
        const now = Date.now();
        this.lastTranscriptAt = now;
        if (!this.firstPartialAt.has(event.itemId)) {
          // Bound metadata even when a provider never finalizes a transcript.
          if (this.firstPartialAt.size >= 64) this.firstPartialAt.delete(this.firstPartialAt.keys().next().value!);
          this.firstPartialAt.set(event.itemId, now);
          this.log('provider_transcript_first', { sessionNumber, final: event.isFinal,
            chars: event.transcript.length, sinceEnergyMs: this.lastEnergyAt ? now - this.lastEnergyAt : null });
        }
        if (event.isFinal) {
          this.log('provider_transcript_final', { sessionNumber, chars: event.transcript.length,
            sinceFirstPartialMs: now - (this.firstPartialAt.get(event.itemId) ?? now) });
          this.firstPartialAt.delete(event.itemId);
        }
      });
      return session;
    };
  }

  private input(frame: Parameters<llm.RealtimeSession['pushAudio']>[0]): void {
    const now = Date.now();
    if (this.lastFrameAt) this.maxFrameGapMs = Math.max(this.maxFrameGapMs, now - this.lastFrameAt);
    this.lastFrameAt = now;
    this.frames++;
    this.inputRate = frame.sampleRate;
    this.inputChannels = frame.channels;
    if (frame.data.length !== frame.samplesPerChannel * frame.channels ||
        frame.data.byteOffset !== 0 || frame.data.byteLength !== frame.data.buffer.byteLength) {
      this.mismatchedFrames++;
    }
    this.audioMs += frame.samplesPerChannel * 1000 / frame.sampleRate;
    // Sparse RMS sample, not speech recognition/VAD. No copy, buffering, tee or second consumer.
    if (this.frames % 10 !== 0 || !frame.data.length) return;
    const stride = Math.max(1, Math.floor(frame.data.length / 80));
    let squares = 0, count = 0;
    for (let i = 0; i < frame.data.length; i += stride) {
      const value = frame.data[i]! / 32768;
      squares += value * value;
      count++;
    }
    const rms = Math.sqrt(squares / count);
    this.peakRms = Math.max(this.peakRms, rms);
    if (rms >= 0.01) {
      this.lastEnergyAt = now;
      // Bounded timestamps only. Energy can also be noise, never proof of speech.
      this.energySamples.push(now);
      if (this.energySamples.length > 200) this.energySamples.shift();
    }
  }

  /** Only assess progress while this learner is present and the input gate is open.
   * AI playout, intentional mute/gating and silence must not trigger a recovery.
   * This is an advisory signal: never replay audio, restart a call or mark data lost.
   */
  checkInputProgress(inputExpected: boolean, now = Date.now()): 'OK' | 'NO_TRANSCRIPT' {
    if (!inputExpected) {
      this.inputExpectedSince = 0;
      this.energySamples.length = 0;
    } else if (!this.inputExpectedSince) {
      this.inputExpectedSince = now;
      this.energySamples.length = 0;
    }
    while (this.energySamples.length && this.energySamples[0]! < now - 15_000) {
      this.energySamples.shift();
    }
    const stillStalled = this.inputHealth === 'NO_TRANSCRIPT' && this.lastTranscriptAt === this.stalledTranscriptAt;
    const observedStall = now - this.inputExpectedSince >= 15_000
      && now - this.lastTranscriptAt >= 15_000
      && now - this.lastEnergyAt <= 3000 && this.energySamples.length >= 15;
    // Once warned, don't turn green just because the learner stopped repeating
    // themselves. Clear on transcript progress or an intentional readiness reset.
    const health = inputExpected && (stillStalled || observedStall) ? 'NO_TRANSCRIPT' : 'OK';
    if (health !== this.inputHealth) {
      this.inputHealth = health;
      if (health === 'NO_TRANSCRIPT') this.stalledTranscriptAt = this.lastTranscriptAt;
      this.log('input_progress', { health, sinceTranscriptMs: now - this.lastTranscriptAt,
        sinceEnergyMs: this.lastEnergyAt ? now - this.lastEnergyAt : null });
    }
    return health;
  }

  snapshot(): void {
    const now = Date.now();
    try {
      this.inspectTransport?.();
      if (this.transport) this.log('provider_wire_snapshot', this.transport.snapshot(now));
    } catch { /* Unsupported SDK internals are not media errors. */ }
    this.log('audio_input_boundary', { windowMs: now - this.lastSnapshotAt,
      frames: this.frames - this.previousFrames,
      sampleRate: this.inputRate, channels: this.inputChannels,
      mismatchedFrames: this.mismatchedFrames,
      audioMs: Math.round(this.audioMs - this.previousAudioMs),
      sinceFrameMs: this.lastFrameAt ? now - this.lastFrameAt : null,
      maxFrameGapMs: this.maxFrameGapMs,
      peakRmsMilli: Math.round(this.peakRms * 1000),
      sinceEnergyMs: this.lastEnergyAt ? now - this.lastEnergyAt : null });
    this.previousFrames = this.frames;
    this.previousAudioMs = this.audioMs;
    this.lastSnapshotAt = now;
    this.maxFrameGapMs = 0;
    this.peakRms = 0;
  }
}
