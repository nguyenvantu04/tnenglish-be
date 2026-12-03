import { readFileSync } from 'node:fs';
import { spawn } from 'node:child_process';

// Repo-configured Cloud values may be supplied by Compose.
// Keep secret-file support for the optional legacy local stack; never log values.
const secrets = {
  LIVEKIT_API_KEY: ['livekit-api-key', 6],
  LIVEKIT_API_SECRET: ['livekit-api-secret', 32],
  SPEAKING_AGENT_TOKEN: ['speaking-agent-token', 32],
};
const env = { ...process.env };
for (const [name, [file, minimum]] of Object.entries(secrets)) {
  const value = (env[name] ?? readFileSync(`/run/secrets/${file}`, 'utf8')).trim();
  if (value.length < minimum) throw new Error(`Missing or invalid worker credential: ${name}`);
  env[name] = value;
}
const child = spawn(process.execPath, ['node_modules/tsx/dist/cli.mjs', 'src/agent.ts', 'start', '--log-level', 'warn'], {
  env, stdio: 'inherit',
});
for (const signal of ['SIGTERM', 'SIGINT']) process.on(signal, () => child.kill(signal));
child.on('error', () => { console.error('Unable to start Speaking worker'); process.exitCode = 1; });
child.on('exit', (code, signal) => { process.exitCode = code ?? (signal === 'SIGTERM' || signal === 'SIGINT' ? 0 : 1); });
