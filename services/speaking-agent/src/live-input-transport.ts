type Fields = Record<string, string | number | boolean | null>;
type AudioInput = { audio?: { data?: string; mimeType?: string } };
type Incoming = { serverContent?: { inputTranscription?: unknown; turnComplete?: boolean;
  modelTurn?: unknown }; toolCall?: unknown; goAway?: unknown };

/** Compatibility adapter for pinned Google plugin 1.10.1. Never retain audio or provider content. */
export class LiveInputTransport {
  private enqueuedBytes = 0;
  private sentBytes = 0;
  private sentChunks = 0;
  private receivedMessages = 0;
  private receivedInputTranscripts = 0;
  private receivedAudioMessages = 0;
  private receivedTurnCompletions = 0;
  private lastSendAt = 0;
  private lastReceiveAt = 0;
  private sendFailures = 0;
  private mimeCorrections = 0;
  private lastSnapshotAt = Date.now();
  private previousSentBytes = 0;
  private previousEnqueuedBytes = 0;
  private previousSentChunks = 0;
  private previousReceivedMessages = 0;
  private state?: () => Fields;

  attach(value: unknown): void {
    // SAFETY: pinned SDK uses ordinary prototype methods. Validate required hooks, preserve this,
    // arguments, return values and exceptions. Fail at startup if an upgrade changes this contract.
    // No node_modules patch, payload logging, extra audio consumer, retry or replay.
    const session = value as {
      sendClientEvent: (event: { type: string; value?: AudioInput }) => unknown;
      sendTask: (connection: { sendRealtimeInput: (input: AudioInput) => unknown }, controller: unknown) => unknown;
      onReceiveMessage: (connection: unknown, message: Incoming) => unknown;
      pendingToolCallIds?: Set<string>;
      sessionShouldClose?: { isSet?: boolean };
    };
    if (typeof session.sendClientEvent !== 'function' || typeof session.sendTask !== 'function' ||
        typeof session.onReceiveMessage !== 'function') throw new Error('Unsupported Live input SDK contract');
    this.state = () => ({ pendingToolCalls: session.pendingToolCallIds instanceof Set
      ? session.pendingToolCallIds.size : null, sdkClosing: session.sessionShouldClose?.isSet ?? null });
    const enqueue = session.sendClientEvent.bind(session);
    session.sendClientEvent = event => {
      if (event.type === 'realtime_input' && event.value?.audio) {
        const audio = event.value.audio;
        // Plugin has already converted to mono PCM16 at 16kHz. Make the wire contract explicit.
        if (audio.mimeType === 'audio/pcm') {
          audio.mimeType = 'audio/pcm;rate=16000';
          this.mimeCorrections++;
        }
        this.enqueuedBytes += this.byteLength(audio.data);
      }
      return enqueue(event);
    };
    const sendTask = session.sendTask.bind(session);
    const wrappedConnections = new WeakSet<object>();
    session.sendTask = (connection, controller) => {
      if (!wrappedConnections.has(connection)) {
        wrappedConnections.add(connection);
        const send = connection.sendRealtimeInput.bind(connection);
        connection.sendRealtimeInput = input => {
          let result: unknown;
          try { result = send(input); }
          catch (error) { this.sendFailures++; throw error; }
          // Google GenAI 2.32.0 sends synchronously. This is NOT server acknowledgement.
          if (input.audio) {
            this.sentBytes += this.byteLength(input.audio.data);
            this.sentChunks++;
            this.lastSendAt = Date.now();
          }
          return result;
        };
      }
      return sendTask(connection, controller);
    };
    const receive = session.onReceiveMessage.bind(session);
    session.onReceiveMessage = (connection, message) => {
      this.receivedMessages++;
      if (message.serverContent?.inputTranscription) this.receivedInputTranscripts++;
      if (message.serverContent?.modelTurn) this.receivedAudioMessages++;
      if (message.serverContent?.turnComplete) this.receivedTurnCompletions++;
      this.lastReceiveAt = Date.now();
      return receive(connection, message);
    };
  }

  private byteLength(base64: string | undefined): number {
    if (typeof base64 !== 'string') return 0;
    const padding = base64.endsWith('==') ? 2 : base64.endsWith('=') ? 1 : 0;
    return Math.max(0, Math.floor(base64.length * 3 / 4) - padding);
  }

  snapshot(now: number): Fields {
    const fields: Fields = { ...this.state?.(), windowMs: now - this.lastSnapshotAt,
      enqueuedAudioMs16k: Math.round((this.enqueuedBytes - this.previousEnqueuedBytes) / 32),
      sentAudioMs16k: Math.round((this.sentBytes - this.previousSentBytes) / 32),
      sentChunks: this.sentChunks - this.previousSentChunks,
      receivedMessages: this.receivedMessages - this.previousReceivedMessages,
      totalReceivedInputTranscripts: this.receivedInputTranscripts,
      totalReceivedModelTurns: this.receivedAudioMessages,
      totalReceivedTurnCompletions: this.receivedTurnCompletions,
      totalEnqueuedBytes: this.enqueuedBytes, totalSentBytes: this.sentBytes,
      mimeCorrections: this.mimeCorrections, sendFailures: this.sendFailures,
      sinceSendMs: this.lastSendAt ? now - this.lastSendAt : null,
      sinceReceiveMs: this.lastReceiveAt ? now - this.lastReceiveAt : null };
    this.previousEnqueuedBytes = this.enqueuedBytes;
    this.previousSentBytes = this.sentBytes;
    this.previousSentChunks = this.sentChunks;
    this.previousReceivedMessages = this.receivedMessages;
    this.lastSnapshotAt = now;
    return fields;
  }
}
