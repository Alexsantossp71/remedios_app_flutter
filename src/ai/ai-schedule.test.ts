/// Testes do consultor de horários no backend: validação de entrada
/// (readScheduleMedications), resolução da cadeia (resolveScheduleProviders),
/// montagem do bloco de dados (buildScheduleDataBlock) e fallback da cadeia
/// com provedores mockados via fetchImpl — nenhum teste faz chamada real.
///
/// Execução: npm run test:api (node --test, glob inclui src/ai/**/*.test.ts).

import { test } from 'node:test';
import assert from 'node:assert/strict';

import type { ProviderConfig, ScheduleMedication } from './contracts.ts';
import { readScheduleMedications } from './request-validator.ts';
import { resolveScheduleProviders, resolveInteractionsProviders, runProviderChain, providerFailureMessage } from './provider-manager.ts';
import { buildScheduleDataBlock } from '../../api/ai-schedule.ts';

const MEDS: ScheduleMedication[] = [
  {
    id: 't1',
    name: 'Losartana',
    dosage: '50mg',
    instructions: 'pela manhã',
    times: ['08:00', '20:00'],
    frequencyDays: 1,
    continuous: true,
  },
  {
    id: 't2',
    name: 'Amoxicilina',
    dosage: '500mg',
    instructions: 'após as refeições',
    times: ['08:00', '16:00', '22:00'],
    frequencyDays: 1,
    continuous: false,
  },
];

const MESSAGES = [
  { role: 'system', content: 'system prompt' },
  { role: 'user', content: 'dados' },
];

function provider(id: string, overrides: Partial<ProviderConfig> = {}): ProviderConfig {
  return {
    id: id as ProviderConfig['id'],
    url: `https://${id}.example/v1/chat/completions`,
    key: `key-${id}`,
    model: `modelo-${id}`,
    timeoutMs: 5_000,
    ...overrides,
  };
}

function openAiOk(content: string): Response {
  const body = JSON.stringify({
    choices: [{ message: { content }, finish_reason: 'stop' }],
  });
  return new Response(body, { status: 200 });
}

/// Resposta 200 truncada por orçamento de tokens — o caso real do consultor
/// (deepseek/glm raciocinam antes do JSON e estouravam o max_tokens).
function openAiTruncated(content: string): Response {
  const body = JSON.stringify({
    choices: [{ message: { content }, finish_reason: 'length' }],
  });
  return new Response(body, { status: 200 });
}

function openAiError(status: number, message: string): Response {
  const body = JSON.stringify({ error: { message, code: status, type: 'invalid_request_error' } });
  return new Response(body, { status });
}

// ===== Validação de entrada =====

test('readScheduleMedications aceita 1..30 medicamentos e normaliza campos', () => {
  const um = readScheduleMedications([
    { id: ' t1 ', name: ' Losartana ', dosage: ' 50mg ', instructions: ' pela manhã ', times: ['08:00'], frequencyDays: 1, continuous: true },
  ]);
  assert.deepEqual(um, [
    { id: 't1', name: 'Losartana', dosage: '50mg', instructions: 'pela manhã', times: ['08:00'], frequencyDays: 1, continuous: true },
  ]);

  const trinta = Array.from({ length: 30 }, (_, i) => ({
    id: `t${i}`,
    name: `M${i}`,
    dosage: '',
    instructions: '',
    times: [],
    frequencyDays: 1,
    continuous: false,
  }));
  assert.notEqual(readScheduleMedications(trinta), null);
});

test('readScheduleMedications rejeita vazio, excesso e campos inválidos', () => {
  assert.equal(readScheduleMedications([]), null); // consultor aceita 1, não 0
  const um = { id: 't1', name: 'A', dosage: '', instructions: '', times: [], frequencyDays: 1, continuous: true };
  const trintaUm = Array.from({ length: 31 }, (_, i) => ({
    id: `t${i}`, name: `M${i}`, dosage: '', instructions: '', times: [], frequencyDays: 1, continuous: false,
  }));
  assert.equal(readScheduleMedications(trintaUm), null);
  assert.equal(readScheduleMedications([{ ...um, id: '' }]), null);
  assert.equal(readScheduleMedications([{ ...um, name: '' }]), null);
  assert.equal(readScheduleMedications([{ ...um, id: 'x'.repeat(81) }]), null);
  assert.equal(readScheduleMedications([{ ...um, name: 'x'.repeat(121) }]), null);
  assert.equal(readScheduleMedications([{ ...um, instructions: 'x'.repeat(301) }]), null);
  assert.equal(readScheduleMedications([{ ...um, continuous: 'sim' }]), null);
  assert.equal(readScheduleMedications([{ ...um, frequencyDays: 0 }]), null);
  assert.equal(readScheduleMedications([{ ...um, frequencyDays: 366 }]), null);
  assert.equal(readScheduleMedications([{ ...um, frequencyDays: 1.5 }]), null);
  assert.equal(readScheduleMedications([{ ...um, times: ['8:00'] }]), null); // sem zero à esquerda
  assert.equal(readScheduleMedications([{ ...um, times: ['24:00'] }]), null);
  assert.equal(readScheduleMedications([{ ...um, times: ['08:60'] }]), null);
  assert.equal(readScheduleMedications([{ ...um, times: ['08h00'] }]), null);
  assert.equal(readScheduleMedications([{ ...um, times: ['08:00', '08:01', '08:02', '08:03', '08:04', '08:05', '08:06', '08:07', '08:08', '08:09', '08:10', '08:11', '08:12'] }]), null);
  assert.equal(readScheduleMedications([um, 'não é objeto']), null);
  assert.equal(readScheduleMedications('não é lista'), null);
});

// ===== Resolução da cadeia =====

test('cadeia do consultor: Pollinations → NVIDIA → Groq, e provedor sem chave é pulado', () => {
  const full = resolveScheduleProviders({
    POLLINATIONS_API_KEY: 'a',
    NVIDIA_API_KEY: 'b',
    GROQ_API_KEY: 'c',
  });
  assert.deepEqual(full.map((p) => p.id), ['pollinations', 'nvidia', 'groq']);
  assert.equal(full[1].model, 'z-ai/glm-5.3-flash');
  assert.equal(full[1].reasoningEffort, 'low');
  assert.equal(full[2].model, 'openai/gpt-oss-120b');

  const soGroq = resolveScheduleProviders({ GROQ_API_KEY: 'c' });
  assert.deepEqual(soGroq.map((p) => p.id), ['groq']);

  const vazia = resolveScheduleProviders({});
  assert.deepEqual(vazia, []);
});

test('env override por operação: NVIDIA_SCHEDULE_MODEL troca só o consultor', () => {
  const env = {
    NVIDIA_API_KEY: 'b',
    NVIDIA_SCHEDULE_MODEL: 'outro/modelo',
  };
  const consultor = resolveScheduleProviders(env);
  assert.equal(consultor[0].model, 'outro/modelo');

  const interacoes = resolveInteractionsProviders(env);
  assert.equal(interacoes[0].model, 'z-ai/glm-5.3-flash');
});

test('orçamento de tempo do consultor: soma dos timeouts cabe no maxDuration de 60 s', () => {
  const chain = resolveScheduleProviders({
    POLLINATIONS_API_KEY: 'a',
    NVIDIA_API_KEY: 'b',
    GROQ_API_KEY: 'c',
  });
  const total = chain.reduce((sum, p) => sum + p.timeoutMs, 0);
  assert.ok(total <= 58_000, `soma dos timeouts (${total} ms) deve caber em 58 s`);
});

// ===== Truncamento de resposta (finish_reason=length) =====

test('resposta truncada (finish_reason=length, JSON aberto) cai no próximo provedor', async () => {
  const tried: Array<string | undefined> = [];
  const fetchImpl = async (url: string | URL | Request, init?: RequestInit) => {
    tried.push(JSON.parse(String(init?.body))['model'] as string | undefined);
    if (tried.length === 1) {
      // Regressão 12/2026: content 200 mas truncado no meio do JSON —
      // antes virava sucesso e o app falhava em "formato esperado".
      return openAiTruncated('{"summary":"ok","suggestions":[{"medicationId":"t1","reason":"Manutenção do horário atual. A prescrição orienta tomar pela manhã com água, e');
    }
    return openAiOk('{"summary":"ok","suggestions":[]}');
  };
  const result = await runProviderChain({
    providers: [provider('pollinations'), provider('nvidia')],
    messages: MESSAGES,
    requestId: 'req-trunc',
    medicationCount: MEDS.length,
    fetchImpl: fetchImpl as typeof fetch,
  });
  assert.equal(result.status, 'success');
  if (result.status === 'success') assert.equal(result.provider, 'nvidia');
  assert.deepEqual(tried, ['modelo-pollinations', 'modelo-nvidia']);
});

test('resposta com finish_reason=length mas JSON aparentemente fechado é aceita', async () => {
  let calls = 0;
  const fetchImpl = async () => {
    calls++;
    return openAiTruncated('{"summary":"ok","suggestions":[]}');
  };
  const result = await runProviderChain({
    providers: [provider('pollinations')],
    messages: MESSAGES,
    requestId: 'req-trunc-ok',
    medicationCount: MEDS.length,
    fetchImpl: fetchImpl as typeof fetch,
  });
  assert.equal(result.status, 'success');
  assert.equal(calls, 1);
  if (result.status === 'success') {
    assert.equal(result.content, '{"summary":"ok","suggestions":[]}');
  }
});

// ===== Fallback da cadeia com o bloco do consultor =====

test('primeiro provedor falha, segundo responde com o JSON do consultor', async () => {
  const tried: Array<string | undefined> = [];
  const fetchImpl = async (url: string | URL | Request, init?: RequestInit) => {
    const headers = (init?.headers ?? {}) as Record<string, string>;
    tried.push(JSON.parse(String(init?.body))['model'] as string | undefined);
    if (tried.length === 1) {
      assert.equal(headers['Authorization'], 'Bearer key-nvidia');
      return openAiError(500, 'down');
    }
    return openAiOk('{"summary":"ok","suggestions":[]}');
  };
  const result = await runProviderChain({
    providers: [provider('nvidia', { reasoningEffort: 'low' }), provider('groq')],
    messages: MESSAGES,
    requestId: 'req-sched',
    medicationCount: MEDS.length,
    fetchImpl: fetchImpl as typeof fetch,
  });
  assert.equal(result.status, 'success');
  if (result.status === 'success') assert.equal(result.provider, 'groq');
  assert.deepEqual(tried, ['modelo-nvidia', 'modelo-groq']);
});

// ===== Bloco de dados =====

test('buildScheduleDataBlock reproduz a linha do cliente Flutter (id | nome | …)', () => {
  const block = buildScheduleDataBlock(MEDS);
  assert.match(block, /Medicamentos do paciente \(id \| nome \| dosagem \| instruções \| frequência \| duração \| horários atuais\):/);
  assert.match(block, /- \[t1\] \| Losartana \| 50mg \| instruções: pela manhã \| todos os dias \| uso contínuo \| horários atuais: 08:00, 20:00/);
  assert.match(block, /- \[t2\] \| Amoxicilina \| 500mg \| instruções: após as refeições \| todos os dias \| por prazo determinado \| horários atuais: 08:00, 16:00, 22:00/);
});

test('buildScheduleDataBlock cobre frequência estendida e campos vazios', () => {
  const block = buildScheduleDataBlock([
    { id: 't3', name: 'Injetável', dosage: '', instructions: '', times: [], frequencyDays: 30, continuous: true },
  ]);
  assert.match(block, /a cada 30 dias/);
  assert.match(block, /dosagem não informada/);
  assert.match(block, /instruções: nenhuma/);
  assert.match(block, /horários atuais: nenhum/);
});

// ===== Mensagem de 502 compartilhada =====

test('providerFailureMessage lista cada provedor reportado', () => {
  assert.equal(
    providerFailureMessage({ pollinations: 'http_400:model_not_found', nvidia: 'timeout:AbortError', groq: 'http_503:down' }),
    'Falha nos provedores (Pollinations: http_400:model_not_found; NVIDIA: timeout:AbortError; Groq: http_503:down).',
  );
  assert.equal(providerFailureMessage({}), 'Os provedores de IA estão temporariamente indisponíveis.');
});
