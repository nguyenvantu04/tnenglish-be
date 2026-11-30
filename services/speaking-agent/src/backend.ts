import { randomUUID } from 'node:crypto';

export interface JobBinding { sessionId: string; connectionId: string }
export interface AgentContext extends JobBinding {
  roomName: string;
  participantIdentity: string;
  deadlineAt: string;
  instructions: string;
  opening: string;
  model: string;
  voiceName: string;
  currentQuestionId: string;
  realtimeApiKey?: string;
  realtimeBaseUrl?: string;
}
interface FinalEvent {
  clientEventId: string;
  sequence: number;
  type: string;
  text: string;
}

/** In-memory delivery only; fail closed rather than keep spending with an unavailable business owner. */
export class SpeakingBackend {
  private readonly base: URL;
  private readonly token: string;
  private readonly workerId = randomUUID();
  private sequence = 0;
  private pending: FinalEvent[] = [];
  private sending?: Promise<void>;
  private deliveryFailed = false;

  constructor(private readonly binding: JobBinding) {
    this.base = new URL(process.env.SPEAKING_SERVICE_URL ?? 'http://localhost:8086');
    this.token = process.env.SPEAKING_AGENT_TOKEN ?? '';
    // Exact local deployment origins only; do not permit arbitrary private-network HTTP.
    // The standalone stack uses the host; the full stack opts into its service DNS.
    const localHttp = ['localhost', '127.0.0.1'].includes(this.base.hostname);
    const dockerHostHttp = process.env.SPEAKING_ALLOW_DOCKER_HOST === 'true'
      && this.base.hostname === 'host.docker.internal' && this.base.port === '8086';
    const composeHttp = process.env.SPEAKING_BACKEND_TRUSTED_HTTP_ORIGIN === 'http://speaking-service:8086'
      && this.base.origin === 'http://speaking-service:8086' && this.base.pathname === '/';
    if (this.token.length < 32 || this.base.username || this.base.password || this.base.search || this.base.hash
      || (this.base.protocol !== 'https:' && !(this.base.protocol === 'http:' && (localHttp || dockerHostHttp || composeHttp)))) {
      throw new Error('Invalid private Speaking backend configuration');
    }
  }

  /** Explicit scalar fields only: never pass errors, context, payloads, URLs or transcripts. */
  diagnostic(event: string, fields: Record<string, string | number | boolean | null> = {}): void {
    console.warn(JSON.stringify({ component: 'speaking-diagnostic', event, at: new Date().toISOString(),
      sessionId: this.binding.sessionId, connectionId: this.binding.connectionId, workerId: this.workerId,
      pendingEvents: this.pending.length, sequence: this.sequence, ...fields }));
  }

  async context(): Promise<AgentContext> { return this.post<AgentContext>('context'); }

  hasPending(): boolean { return this.pending.length > 0; }

  enqueue(type: string, text: string, clientEventId: string = randomUUID()): string {
    if (!text.trim()) return '';
    if (text.length > 2000 || this.pending.length >= 100) {
      this.deliveryFailed = true;
      this.diagnostic('delivery_limit', { textLength: text.length });
      throw new Error('Final transcript delivery limit exceeded');
    }
    this.pending.push({ clientEventId, sequence: ++this.sequence, type, text });
    return clientEventId;
  }

  async flush(): Promise<void> {
    if (this.sending) return this.sending;
    this.sending = this.drain().finally(() => { this.sending = undefined; });
    return this.sending;
  }

  private async drain(): Promise<void> {
    while (this.pending.length) {
      const events = this.pending.slice(0, 50);
      const result = await this.post<{ accepted: string[]; duplicate: string[] }>('events', { events });
      const ack = new Set([...result.accepted, ...result.duplicate]);
      if (!events.every(event => ack.has(event.clientEventId))) {
        this.diagnostic('delivery_ack_incomplete', { sent: events.length, acknowledged: ack.size });
        throw new Error('Incomplete transcript acknowledgement');
      }
      this.pending = this.pending.filter(event => !ack.has(event.clientEventId));
      this.diagnostic('delivery_ack', { sent: events.length, accepted: result.accepted.length,
        duplicate: result.duplicate.length, lastSequence: events.at(-1)!.sequence });
    }
  }

  async close(complete: boolean): Promise<void> {
    let synced = false;
    try { await this.flush(); synced = this.pending.length === 0 && !this.deliveryFailed; }
    finally {
      this.diagnostic('delivery_close', { requestedComplete: complete, synced });
      await this.post('close', { complete: complete && synced });
    }
  }

  private async post<T>(action: string, body?: unknown): Promise<T> {
    const { sessionId, connectionId } = this.binding;
    const url = new URL(`/internal/speaking/agent/sessions/${sessionId}/connections/${connectionId}/${action}`, this.base);
    // Context includes a bounded Auth call (4s) and owner lock wait (5s). A 1.8s
    // timeout plus retries stacked abandoned requests and tore down healthy media.
    // A fast transient context failure may retry inside the SAME 12s total budget.
    // A timed-out request does not start another full budget or extend revocation.
    // Event/close also take the owner's lock (up to 5s). Do not abandon them at
    // 1.8s and stack retries behind the same lock. Retries keep stable event IDs;
    // authorization rejection is still terminal and pending storage stays bounded.
    const timeoutMs = action === 'context' ? 12000 : 6500;
    const maxAttempts = action === 'context' ? 2 : 3;
    const requestDeadline = Date.now() + (action === 'context' ? 12000 : 8000);
    // Never log transcript, token, URL, provider errors or response body.
    for (let attempt = 0; attempt < maxAttempts; attempt++) {
      const startedAt = Date.now();
      let status: number | null = null;
      try {
        const response = await fetch(url, {
          method: 'POST', redirect: 'error',
          signal: AbortSignal.timeout(Math.max(1, Math.min(timeoutMs, requestDeadline - Date.now()))),
          headers: { 'X-Speaking-Agent-Token': this.token, 'X-Speaking-Worker-Id': this.workerId, 'Content-Type': 'application/json' },
          body: body === undefined ? undefined : JSON.stringify(body),
        });
        status = response.status;
        if (!response.ok) {
          if (response.status < 500) throw new BackendRejected(response.status);
          throw new Error('Speaking owner unavailable');
        }
        const result = await response.json() as T;
        const elapsedMs = Date.now() - startedAt;
        if (action !== 'context' || elapsedMs >= 500 || attempt > 0) {
          this.diagnostic('backend_request_ok', { action, attempt: attempt + 1, status, elapsedMs });
        }
        return result;
      } catch (error) {
        const terminal = error instanceof BackendRejected || attempt === maxAttempts - 1
          || requestDeadline - Date.now() < 1500;
        this.diagnostic('backend_request_failed', { action, attempt: attempt + 1, status,
          elapsedMs: Date.now() - startedAt, terminal, ...diagnosticFailure(error) });
        if (terminal) throw error;
        await new Promise(resolve => setTimeout(resolve, 150 * (attempt + 1)));
      }
    }
    throw new Error('Speaking owner unavailable');
  }
}

export class BackendRejected extends Error {
  constructor(readonly status: number) { super(`Speaking owner rejected request (${status})`); }
}

/** Classify errors without serializing provider messages, URLs, headers or nested causes. */
export function diagnosticFailure(error: unknown): { failure: string; statusCode: number | null } {
  const value = error !== null && typeof error === 'object' ? error as Record<string, unknown> : {};
  const name = error instanceof Error ? error.name : '';
  const failure = error instanceof BackendRejected ? 'backend_rejected'
    : name === 'TimeoutError' ? 'timeout' : name === 'AbortError' ? 'aborted'
    : name === 'TypeError' ? 'transport_or_type' : 'other';
  const code = value.statusCode ?? value.status ?? value.code;
  return { failure, statusCode: typeof code === 'number' && Number.isInteger(code)
    && code >= 100 && code <= 599 ? code : null };
}

export function readBinding(metadata: string): JobBinding {
  const value: unknown = JSON.parse(metadata);
  const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
  if (typeof value !== 'object' || value === null || !('sessionId' in value) || !('connectionId' in value)
    || typeof value.sessionId !== 'string' || typeof value.connectionId !== 'string'
    || !uuid.test(value.sessionId) || !uuid.test(value.connectionId)) throw new Error('Invalid dispatch binding');
  return { sessionId: value.sessionId, connectionId: value.connectionId };
}
