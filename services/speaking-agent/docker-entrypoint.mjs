import { readFileSync } from 'node:fs';
import { spawn } from 'node:child_process';

// Secrets are mounted read-only at runtime; never copied into the image or printed.
const secrets = {
  LIVEKIT_API_KEY: ['livekit-api-key', 6],
  LIVEKIT_API_SECRET: ['livekit-api-secret', 32],
  SPEAKING_AGENT_TOKEN: ['speaking-agent-token', 32],
  GOOGLE_API_KEY: ['gemini-api-key', 20],
};
const env = { ...process.env };
for (const [name, [file, minimum]] of Object.entries(secrets)) {
  const value = readFileSync(`/run/secrets/${file}`, 'utf8').trim();
  if (value.length < minimum) throw new Error(`Missing or invalid secret file: ${file}`);
  env[name] = value;
}
const child = spawn(process.execPath, ['node_modules/tsx/dist/cli.mjs', 'src/agent.ts', 'dev', '--log-level', 'warn'], {
  env, stdio: 'inherit',
});
for (const signal of ['SIGTERM', 'SIGINT']) process.on(signal, () => child.kill(signal));
child.on('error', () => { console.error('Unable to start Speaking worker'); process.exitCode = 1; });
child.on('exit', (code, signal) => { process.exitCode = code ?? (signal === 'SIGTERM' || signal === 'SIGINT' ? 0 : 1); });
