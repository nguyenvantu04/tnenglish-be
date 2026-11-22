// Run precompiled classes for the explicitly isolated home-preview Spring profile.
// No tests, packaging, schema migration or deployment. Compile dependencies once beforehand.
import { readFileSync, existsSync } from 'node:fs';
import { resolve, delimiter } from 'node:path';
import { spawn } from 'node:child_process';
const service = process.argv[2];
const services = {
  api: ['services/api', 'com.example.tnenglish.TnenglishApplication'],
  auth: ['services/auth-service', 'com.example.tnenglish.authservice.AuthServiceApplication'],
  dictation: ['services/dictation-service', 'com.example.tnenglish.dictationworker.DictationWorkerApplication'],
  shadowing: ['services/shadowing-service', 'com.example.tnenglish.shadowingservice.ShadowingServiceApplication'],
  vocabulary: ['services/vocabulary-service', 'com.example.tnenglish.vocabularyservice.VocabularyServiceApplication'],
  gateway: ['gateway', 'com.example.tnenglish.gateway.GatewayApplication'],
};
if (!services[service]) throw new Error('Choose api/auth/dictation/shadowing/vocabulary/gateway');
const [module, main] = services[service];
const base = resolve(module);
const dependencies = readFileSync(resolve(base, 'target/home-preview-classpath.txt'), 'utf8').trim().split(delimiter);
const classpath = [resolve(base, 'target/classes'), resolve('common/target/classes'), ...dependencies].join(delimiter);
if (!existsSync(resolve(base, 'target/classes'))) throw new Error('Compile dev classes first');
const child = spawn('java', ['-cp', classpath, main, '--spring.profiles.active=home-preview'], {
  cwd: process.cwd(), stdio: 'inherit', env: process.env,
});
for (const signal of ['SIGINT', 'SIGTERM']) process.on(signal, () => child.kill(signal));
child.on('exit', code => process.exitCode = code ?? 1);
