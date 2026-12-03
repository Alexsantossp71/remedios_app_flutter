/// Endpoint do consultor de horários (mesma arquitetura da checagem de
/// interações: autenticação do app, rate limit, parse, validação de
/// entrada, montagem do prompt e mapeamento da cadeia de provedores).
///
/// Por que a cadeia vive AQUI e não no Cloudflare Worker: o caminho
/// navegador → workers.dev depende de terceiros fora do controle do app
/// (allowlist de origem do Worker, bot protection do Cloudflare, bloqueio
/// de *.workers.dev por redes corporativas/provedores). A checagem de
/// interações migrou para a API serverless da Vercel pelo mesmo motivo
/// (91cd1ee) e passou a responder com consistência; o consultor ficou
/// para trás e era a última ferramenta de IA ainda presa ao Worker
/// (relato do usuário 12/2026: "o consultor de horários não funciona").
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

import type { ScheduleMedication } from '../src/ai/contracts.ts';
import { logEvent } from '../src/ai/logger.ts';
import {
  parseJsonBody,
  readScheduleMedications,
  isRecord,
} from '../src/ai/request-validator.ts';
import { createDailyRateLimiter } from '../src/ai/rate-limit.ts';
import {
  providerFailureMessage,
  resolveScheduleProviders,
  runProviderChain,
} from '../src/ai/provider-manager.ts';

export const config = { runtime: 'nodejs' };

const SCOPE = 'ai-schedule';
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

/// Espelho verbatim do `schedulePrompt` do app (lib/services/ai/ai_prompts.dart).
/// Qualquer mudança aqui deve ser replicada lá e coberta pelos testes dos
/// dois lados.
const SYSTEM_PROMPT = [
  'Você é um assistente que apenas apresenta opções de organização de horários para revisão humana. Você NÃO é médico nem farmacêutico e NÃO faz prescrição.',
  'Responda APENAS com JSON válido: {"summary":"...","suggestions":[{"medicationId":"...","medicationName":"...","suggestedTimes":["07:30"],"reason":"...","warnings":["..."]}]}.',
  'Regras obrigatórias:',
  '- Nunca altere nem sugira alterar dose, quantidade de doses, frequência, duração ou intervalo prescrito. A tarefa é limitada ao horário do relógio.',
  '- Se a receita trouxer horários fixos, mantenha-os exatamente.',
  '- Se não houver dados suficientes para verificar que a mudança respeita a prescrição, mantenha os horários atuais e explique a limitação.',
  '- Não deduza horários clinicamente equivalentes, não invente intervalos e não presuma que horários podem ser movidos.',
  '- Não recomende iniciar, suspender, substituir, aumentar ou reduzir medicamentos.',
  '- Inclua um item por medicamento usando o medicationId exato. Se não houver mudança segura e justificável, devolva os horários atuais.',
  '- warnings deve explicitar qualquer informação ausente ou ponto que precise de confirmação profissional.',
  '- Português do Brasil, linguagem simples.',
].join('\n');

/// Bloco de dados enviado ao modelo — MESMA linha por medicamento do
/// cliente Flutter (`buildScheduleDataBlock` em ai_models.dart, fixado por
/// teste): `[id] | nome | dosagem | instruções | frequência | duração |
/// horários atuais`. Quem parseia a resposta é o app, que já valida os ids.
export function buildScheduleDataBlock(medications: ScheduleMedication[]): string {
  const lines = medications.map((med) => {
    const frequency = med.frequencyDays > 1
      ? `a cada ${med.frequencyDays} dias`
      : 'todos os dias';
    const duration = med.continuous ? 'uso contínuo' : 'por prazo determinado';
    const dosage = med.dosage || 'dosagem não informada';
    const instructions = med.instructions || 'nenhuma';
    const times = med.times.length ? med.times.join(', ') : 'nenhum';
    const parts = [
      `[${med.id}]`,
      med.name,
      dosage,
      `instruções: ${instructions}`,
      frequency,
      duration,
      `horários atuais: ${times}`,
    ];
    return `- ${parts.join(' | ')}`;
  });
  return `Medicamentos do paciente (id | nome | dosagem | instruções | frequência | duração | horários atuais):\n${lines.join('\n')}`;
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
  const medications = readScheduleMedications(body['medications']);
  if (!medications) {
    logEvent(SCOPE, 'request_rejected', { requestId, reason: 'invalid_medications' });
    sendJson(res, 400, { error: 'invalid_medications', requestId });
    return;
  }
  rateLimiter.registerHit(ip);

  const chain = resolveScheduleProviders(process.env);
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

  const messages = [
    { role: 'system', content: SYSTEM_PROMPT },
    { role: 'user', content: buildScheduleDataBlock(medications) },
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
