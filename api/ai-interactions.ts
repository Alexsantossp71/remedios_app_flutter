/// Endpoint da checagem de interações (especificação 3.2).
///
/// Responsabilidades do endpoint: autenticação do app, rate limit, parse,
/// validação de entrada, montagem do prompt da operação e mapeamento do
/// resultado da cadeia de provedores para a resposta HTTP. Toda a seleção
/// de provedor, fallback, timeout individual e validação de resposta vive
/// em src/ai/ (spec 6) e é testada em src/ai/ai-interactions.test.ts.
///
/// Contrato público (estável para o app Flutter):
/// - 200 { content, provider, requestId }
/// - 405 { error: method_not_allowed }
/// - 401 { error: unauthorized_app }
/// - 429 { error: rate_limited }
/// - 400 { error: invalid_request | invalid_medications, requestId }
/// - 503 { error: ai_provider_not_configured, requestId }  (nenhum provedor configurado)
/// - 502 { error: ai_providers_unavailable, requestId, providers: { ... } }

import { randomUUID } from 'node:crypto';

import type { ProviderId } from '../src/ai/contracts.ts';
import { logEvent } from '../src/ai/logger.ts';
import { parseJsonBody, readMedications, isRecord } from '../src/ai/request-validator.ts';
import { createDailyRateLimiter } from '../src/ai/rate-limit.ts';
import { resolveInteractionsProviders, runProviderChain } from '../src/ai/provider-manager.ts';

export const config = { runtime: 'nodejs' };

const SCOPE = 'ai-interactions';
const RATE_LIMIT_PER_DAY = 30;
const rateLimiter = createDailyRateLimiter(RATE_LIMIT_PER_DAY);

interface RequestLike {
  method?: string;
  headers?: Record<string, string | string[] | undefined>;
  body?: unknown;
}
interface ResponseLike {
  status(code: number): ResponseLike;
  json(body: unknown): unknown;
}
function sendJson(res: ResponseLike, status: number, body: unknown): void {
  res.status(status).json(body);
}
function requireAppToken(req: RequestLike): boolean {
  const received = req.headers?.['x-app-token'];
  const value = Array.isArray(received) ? received[0] : received;
  return value === 'remedios-na-hora-app-v1';
}
function clientIp(req: RequestLike): string {
  const forwarded = req.headers?.['x-forwarded-for'];
  const value = Array.isArray(forwarded) ? forwarded[0] : forwarded;
  return value?.split(',')[0]?.trim() || 'unknown';
}

const SYSTEM_PROMPT = [
  'Analise medicamentos para identificar possíveis duplicidades de princípio ativo e interações clinicamente reconhecidas.',
  'Você é um assistente informativo, não um farmacêutico responsável pelo paciente.',
  'Responda APENAS com JSON válido no formato: {"summary":"...","duplicates":[{"activeIngredient":"...","medications":["..."],"note":"..."}],"interactions":[{"severity":"alta|moderada|baixa","medications":["..."],"description":"...","recommendation":"..."}],"sources":[{"name":"fonte clínica realmente consultada","date":"data se conhecida"}]}.',
  'Não invente fontes, datas, princípios ativos ou interações. Se não puder verificar fontes, sources deve ser [].',
  'Não declare combinações seguras nem ausência de risco. Ausência de alertas não exclui interações.',
  'Nunca recomende iniciar, suspender, substituir, aumentar ou reduzir medicamentos, doses ou frequências.',
  'Oriente confirmar alertas com médico ou farmacêutico. Análise preliminar e educativa; não substitui verificação farmacêutica.',
  'Português do Brasil.',
].join('\n');

/// Rótulo PT-BR por provedor para a mensagem de erro do app.
const PROVIDER_LABELS: Record<ProviderId, string> = {
  pollinations: 'Pollinations',
  nvidia: 'NVIDIA',
  groq: 'Groq',
};
export function providerFailureMessage(errors: Partial<Record<ProviderId, string>>): string {
  const parts = Object.entries(errors).map(
    ([id, code]) => `${PROVIDER_LABELS[id as ProviderId]}: ${code ?? 'not_attempted'}`,
  );
  if (parts.length === 0) return 'Os provedores de IA estão temporariamente indisponíveis.';
  return `Falha nos provedores (${parts.join('; ')}).`;
}

export default async function handler(req: RequestLike, res: ResponseLike): Promise<void> {
  const requestId = randomUUID();
  const requestStartedAt = Date.now();
  logEvent(SCOPE, 'request_received', { requestId, method: req.method || 'unknown' });
  if (req.method !== 'POST') { sendJson(res, 405, { error: 'method_not_allowed' }); return; }
  if (!requireAppToken(req)) { sendJson(res, 401, { error: 'unauthorized_app' }); return; }
  const ip = clientIp(req);
  if (rateLimiter.isLimited(ip)) {
    logEvent(SCOPE, 'request_rejected', { requestId, reason: 'rate_limited' });
    sendJson(res, 429, { error: 'rate_limited' });
    return;
  }
  const body = parseJsonBody(req);
  if (!isRecord(body)) { sendJson(res, 400, { error: 'invalid_request' }); return; }
  const medications = readMedications(body['medications']);
  if (!medications) {
    logEvent(SCOPE, 'request_rejected', { requestId, reason: 'invalid_medications' });
    sendJson(res, 400, { error: 'invalid_medications', requestId });
    return;
  }
  rateLimiter.registerHit(ip);

  const chain = resolveInteractionsProviders(process.env);
  logEvent(SCOPE, 'request_validated', {
    requestId,
    medicationCount: medications.length,
    chain: chain.map((p) => p.id).join(','),
    chainLength: chain.length,
  });
  if (chain.length === 0) {
    logEvent(SCOPE, 'request_failed', { requestId, reason: 'providers_not_configured', durationMs: Date.now() - requestStartedAt });
    sendJson(res, 503, { error: 'ai_provider_not_configured', requestId });
    return;
  }

  const medicationText = medications.map((m, i) => `${i + 1}. ${m.name}${m.dosage ? ` — ${m.dosage}` : ''}`).join('\n');
  const messages = [
    { role: 'system', content: SYSTEM_PROMPT },
    { role: 'user', content: `Medicamentos em uso:\n${medicationText}` },
  ];

  const result = await runProviderChain({
    providers: chain,
    messages,
    requestId,
    medicationCount: medications.length,
  });

  if (result.status === 'success') {
    logEvent(SCOPE, 'request_succeeded', {
      requestId,
      provider: result.provider,
      durationMs: Date.now() - requestStartedAt,
    });
    sendJson(res, 200, { content: result.content, provider: result.provider, requestId });
    return;
  }

  const providersReport: Record<string, string> = {};
  for (const config of chain) {
    providersReport[config.id] = result.errors[config.id] || 'not_attempted';
  }
  logEvent(SCOPE, 'request_failed', {
    requestId,
    reason: 'all_providers_unavailable',
    durationMs: Date.now() - requestStartedAt,
    ...providersReport,
  });
  sendJson(res, 502, {
    error: 'ai_providers_unavailable',
    requestId,
    providers: providersReport,
  });
}
