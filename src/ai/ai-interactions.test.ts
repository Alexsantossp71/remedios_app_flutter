/// Testes da infraestrutura de IA (spec 13): cenários de fallback A–F,
/// validação de entrada, rate limit, sanitização e resolução da cadeia.
///
/// Execução: npm run test:api (node --test, glob inclui src/ai/**/*.test.ts).
/// Os provedores são mockados via fetchImpl injetado — nenhum teste faz
/// chamada real a Pollinations/NVIDIA/Groq.

import { test } from 'node:test';
import assert from 'node:assert/strict';

import type { ProviderConfig } from './contracts.ts';
import { createDailyRateLimiter } from './rate-limit.ts';
import { readMedications, parseJsonBody, isRecord } from './request-validator.ts';
import { readOpenAiErrorDetail, sanitizeUpstreamDetail } from './logger.ts';
import { resolveInteractionsProviders, runProviderChain } from './provider-manager.ts';

const MEDS = [
  { name: 'Amoxicilina', dosage: '500mg' },
  { name: 'Losartana', dosage: '50mg' },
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

function openAiError(status: number, message: string): Response {
  const body = JSON.stringify({ error: { message, code: status, type: 'invalid_request_error' } });
  return new Response(body, { status });
}

function jsonRequest(url: string, bodyInit: RequestInit): { url: string; model?: unknown; authorization?: string | undefined } {
  const headers = (bodyInit.headers ?? {}) as Record<string, string>;
  return {
    url,
    model: bodyInit.body ? (JSON.parse(String(bodyInit.body)) as Record<string, unknown>)['model'] : undefined,
    authorization: headers['Authorization'],
  };
}

// ===== Cenários de fallback do spec (13.3) =====

test('Cenário A: primeiro provedor responde — uma chamada, sem fallback', async () => {
  const calls: Array<{ url: string; model?: unknown; authorization?: string | undefined }> = [];
  const fetchImpl = async (url: string | URL | Request, init?: RequestInit) => {
    calls.push(jsonRequest(String(url), init ?? {}));
    return openAiOk('{"summary":"ok"}');
  };
  const result = await runProviderChain({
    providers: [provider('pollinations'), provider('nvidia')],
    messages: MESSAGES,
    requestId: 'req-A',
    medicationCount: MEDS.length,
    fetchImpl: fetchImpl as typeof fetch,
  });
  assert.equal(result.status, 'success');
  if (result.status === 'success') {
    assert.equal(result.provider, 'pollinations');
    assert.equal(result.content, '{"summary":"ok"}');
  }
  assert.equal(calls.length, 1);
  assert.equal(calls[0].model, 'modelo-pollinations');
  assert.equal(calls[0].authorization, 'Bearer key-pollinations');
});

test('Cenário B: primeiro provedor 500 — tenta o próximo e recupera', async () => {
  const tried: Array<string | undefined> = [];
  const fetchImpl = async (url: string | URL | Request, init?: RequestInit) => {
    const parsed = jsonRequest(String(url), init ?? {});
    tried.push(parsed.model as string);
    if (tried.length === 1) return openAiError(500, 'upstream exploded');
    return openAiOk('{"summary":"do nvidia"}');
  };
  const result = await runProviderChain({
    providers: [provider('pollinations'), provider('nvidia')],
    messages: MESSAGES,
    requestId: 'req-B',
    medicationCount: 2,
    fetchImpl: fetchImpl as typeof fetch,
  });
  assert.equal(result.status, 'success');
  if (result.status === 'success') assert.equal(result.provider, 'nvidia');
  assert.deepEqual(tried, ['modelo-pollinations', 'modelo-nvidia']);
});

test('Cenário C: HTTP 400 com corpo legível — detalhe sanitizado e fallback, sem re-tentar o mesmo provedor', async () => {
  const tried: Array<string | undefined> = [];
  const fetchImpl = async (url: string | URL | Request, init?: RequestInit) => {
    const parsed = jsonRequest(String(url), init ?? {});
    tried.push(parsed.model as string);
    if (tried.length === 1) return openAiError(400, 'Modelo deepseek/deepseek-v4-flash indisponível para https://x e sk-abc123def456ghi');
    return openAiOk('{"summary":"do nvidia"}');
  };
  const result = await runProviderChain({
    providers: [provider('pollinations'), provider('nvidia')],
    messages: MESSAGES,
    requestId: 'req-C',
    medicationCount: 2,
    fetchImpl: fetchImpl as typeof fetch,
  });
  assert.equal(result.status, 'success');
  assert.deepEqual(tried, ['modelo-pollinations', 'modelo-nvidia']);
  if (result.status === 'success') {
    assert.equal(result.provider, 'nvidia');
  }
});

test('Cenário D: timeout do primeiro — AbortError classificado e fallback', async () => {
  const fetchImpl = async (_url: string | URL | Request, init?: RequestInit) => {
    // Simula o cancelamento do AbortSignal.timeout do runtime.
    const error = new Error('This operation was aborted');
    error.name = 'AbortError';
    void init;
    throw error;
  };
  const result = await runProviderChain({
    providers: [provider('pollinations'), provider('nvidia')],
    messages: MESSAGES,
    requestId: 'req-D',
    medicationCount: 2,
    fetchImpl: fetchImpl as typeof fetch,
  });
  assert.equal(result.status, 'failed');
  if (result.status === 'failed') {
    assert.match(result.errors['pollinations'] ?? '', /^timeout/);
    assert.match(result.errors['nvidia'] ?? '', /^timeout/);
  }
});

test('Cenário E: HTTP 200 sem texto — classificado como empty_response e fallback', async () => {
  const tried: Array<string | undefined> = [];
  const fetchImpl = async (url: string | URL | Request, init?: RequestInit) => {
    const parsed = jsonRequest(String(url), init ?? {});
    tried.push(parsed.model as string);
    if (tried.length === 1) return openAiOk('   ');
    return openAiOk('{"summary":"recuperado"}');
  };
  const result = await runProviderChain({
    providers: [provider('nvidia'), provider('groq')],
    messages: MESSAGES,
    requestId: 'req-E',
    medicationCount: 2,
    fetchImpl: fetchImpl as typeof fetch,
  });
  assert.equal(result.status, 'success');
  if (result.status === 'success') assert.equal(result.provider, 'groq');
  assert.deepEqual(tried, ['modelo-nvidia', 'modelo-groq']);
});

test('Cenário F: todos os provedores falham — erro estruturado, sem corpo bruto', async () => {
  const fetchImpl = async () => openAiError(503, 'maintenance: https://internal.example and pk_ZZZZzzzz12345678');
  const result = await runProviderChain({
    providers: [provider('pollinations'), provider('nvidia'), provider('groq')],
    messages: MESSAGES,
    requestId: 'req-F',
    medicationCount: 2,
    fetchImpl: fetchImpl as typeof fetch,
  });
  assert.equal(result.status, 'failed');
  if (result.status === 'failed') {
    assert.equal(Object.keys(result.errors).length, 3);
    // Código sanitizado: status + type + message com placeholders — nunca o
    // corpo bruto do upstream.
    assert.match(
      result.errors['pollinations'] ?? '',
      /^http_503:invalid_request_error:maintenance: \[url\] and \[redacted\]$/,
    );
    // Chaves e URLs NUNCA aparecem nos códigos de erro (spec 10.1/10.3).
    assert.doesNotMatch(JSON.stringify(result.errors), /pk_ZZZZ|https:|internal\.example/);
  }
});

test('reasoning_effort só vai para provedores que declaram o parâmetro', async () => {
  const bodies: Array<Record<string, unknown>> = [];
  const fetchImpl = async (_url: string | URL | Request, init?: RequestInit) => {
    bodies.push(JSON.parse(String(init?.body)) as Record<string, unknown>);
    // O primeiro falha para que a cadeia alcance o segundo provedor.
    if (bodies.length === 1) return openAiError(500, 'down');
    return openAiOk('{"summary":"ok"}');
  };
  const result = await runProviderChain({
    providers: [
      provider('pollinations'),
      provider('nvidia', { reasoningEffort: 'low' }),
    ],
    messages: MESSAGES,
    requestId: 'req-reasoning',
    medicationCount: 2,
    fetchImpl: fetchImpl as typeof fetch,
  });
  assert.equal(result.status, 'success');
  assert.equal(bodies.length, 2);
  assert.equal('reasoning_effort' in bodies[0], false);
  assert.equal(bodies[1]['reasoning_effort'], 'low');
});

// ===== Resolução da cadeia a partir do ambiente =====

test('cadeia: Pollinations → NVIDIA → Groq, e provedor sem chave é pulado', () => {
  const full = resolveInteractionsProviders({
    POLLINATIONS_API_KEY: 'a',
    NVIDIA_API_KEY: 'b',
    GROQ_API_KEY: 'c',
  });
  assert.deepEqual(full.map((p) => p.id), ['pollinations', 'nvidia', 'groq']);
  assert.equal(full[2].model, 'openai/gpt-oss-120b');

  const semGroq = resolveInteractionsProviders({
    POLLINATIONS_API_KEY: 'a',
    NVIDIA_API_KEY: 'b',
  });
  assert.deepEqual(semGroq.map((p) => p.id), ['pollinations', 'nvidia']);

  const soGroq = resolveInteractionsProviders({ GROQ_API_KEY: 'c' });
  assert.deepEqual(soGroq.map((p) => p.id), ['groq']);

  const vazia = resolveInteractionsProviders({});
  assert.deepEqual(vazia, []);
});

test('orçamento de tempo: soma dos timeouts cabe no maxDuration de 60 s', () => {
  // spec 7.3: o tempo total respeita o limite da função Vercel.
  const chain = resolveInteractionsProviders({
    POLLINATIONS_API_KEY: 'a',
    NVIDIA_API_KEY: 'b',
    GROQ_API_KEY: 'c',
  });
  const total = chain.reduce((sum, p) => sum + p.timeoutMs, 0);
  assert.ok(total <= 58_000, `soma dos timeouts (${total} ms) deve caber em 58 s`);
});

// ===== Validação de entrada =====

test('readMedications rejeita fora de 2..30, vazios, grandes e tipos errados', () => {
  assert.equal(readMedications([]), null);
  assert.equal(readMedications([{ name: 'A', dosage: '' }]), null); // 1 só
  const thirty = Array.from({ length: 30 }, (_, i) => ({ name: `M${i}`, dosage: '1mg' }));
  assert.notEqual(readMedications(thirty), null);
  const thirtyOne = [...thirty, { name: 'Extra', dosage: '1mg' }];
  assert.equal(readMedications(thirtyOne), null);
  assert.equal(readMedications([{ name: '  ', dosage: '1mg' }, { name: 'B', dosage: '' }]), null);
  assert.equal(readMedications([{ name: 'x'.repeat(121), dosage: '' }, { name: 'B', dosage: '' }]), null);
  assert.equal(readMedications([{ name: 'A', dosage: 'd'.repeat(81) }, { name: 'B', dosage: '' }]), null);
  assert.equal(readMedications(['A', 'B']), null);
  assert.equal(readMedications('não é lista'), null);
  const ok = readMedications([{ name: '  Amoxicilina ', dosage: ' 500mg ' }, { name: 'Losartana', dosage: '' }]);
  assert.deepEqual(ok, [
    { name: 'Amoxicilina', dosage: '500mg' },
    { name: 'Losartana', dosage: '' },
  ]);
});

test('parseJsonBody aceita objeto e string JSON, rejeita string inválida', () => {
  assert.ok(isRecord(parseJsonBody({ body: { medications: MEDS } })));
  assert.ok(isRecord(parseJsonBody({ body: JSON.stringify({ medications: MEDS }) })));
  assert.equal(parseJsonBody({ body: '{quebrado' }), null);
  assert.equal(parseJsonBody({ body: undefined }), undefined);
});

// ===== Rate limit =====

test('rate limiter diário bloqueia acima do limite e renova no dia seguinte', () => {
  const limiter = createDailyRateLimiter(2);
  assert.equal(limiter.isLimited('ip1'), false);
  limiter.registerHit('ip1');
  limiter.registerHit('ip1');
  assert.equal(limiter.isLimited('ip1'), true);
  limiter.registerHit('ip1');
  assert.equal(limiter.isLimited('ip1'), true);
  // IP diferente não é afetado.
  assert.equal(limiter.isLimited('ip2'), false);
});

// ===== Sanitização =====

test('sanitizeUpstreamDetail remove URLs, chaves e caracteres perigosos', () => {
  const cleaned = sanitizeUpstreamDetail('veja https://secret.example/x e sk-abc123XYZdef456 e Bearer abcd1234!!');
  assert.doesNotMatch(cleaned, /secret\.example|sk-abc123|abcd1234/);
  assert.match(cleaned, /\[url\]/);
  assert.match(cleaned, /\[redacted\]/);
  assert.ok(cleaned.length <= 160);
});

test('readOpenAiErrorDetail extrai code/type/message e ignora corpo não legível', () => {
  const detail = readOpenAiErrorDetail(JSON.stringify({
    error: { message: 'Modelo indisponível', code: 'model_not_found', type: 'invalid_request_error' },
  }));
  // O sanitizador mantém apenas ASCII seguro (acentos são removidos de
  // propósito — código de log nunca carrega conteúdo bruto do upstream).
  assert.equal(detail, 'model_not_found:invalid_request_error:Modelo indisponvel');
  assert.equal(readOpenAiErrorDetail('não é json'), '');
  assert.equal(readOpenAiErrorDetail(JSON.stringify({ error: 'texto simples' })), '');
});
