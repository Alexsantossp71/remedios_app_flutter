import { randomUUID } from 'node:crypto';

export const config = { runtime: 'nodejs' };

function logEvent(event: string, fields: Record<string, string | number | boolean | null>): void {
  // Never log medication names, dosages, prompts, authorization headers, or API keys.
  console.info(JSON.stringify({ scope: 'ai-interactions', event, ...fields }));
}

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
function parseBody(req: RequestLike): unknown {
  if (typeof req.body !== 'string') return req.body;
  try { return JSON.parse(req.body); } catch { return null; }
}
function requireAppToken(req: RequestLike, res: ResponseLike): boolean {
  const received = req.headers?.['x-app-token'];
  const value = Array.isArray(received) ? received[0] : received;
  if (value !== 'remedios-na-hora-app-v1') {
    sendJson(res, 401, { error: 'unauthorized_app' });
    return false;
  }
  return true;
}
const hits = new Map<string, { day: string; count: number }>();
function isLimited(ip: string): boolean {
  const day = new Date().toISOString().slice(0, 10);
  const entry = hits.get(ip);
  if (!entry || entry.day !== day) {
    hits.set(ip, { day, count: 0 });
    return false;
  }
  return entry.count >= 30;
}
function registerHit(ip: string): void {
  const entry = hits.get(ip);
  if (entry) entry.count += 1;
}
function clientIp(req: RequestLike): string {
  const forwarded = req.headers?.['x-forwarded-for'];
  const value = Array.isArray(forwarded) ? forwarded[0] : forwarded;
  return value?.split(',')[0]?.trim() || 'unknown';
}
const MAX_MEDICATIONS = 30;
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

type Medication = { name: string; dosage: string };
function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === 'object' && value !== null && !Array.isArray(value);
}
function readMedications(value: unknown): Medication[] | null {
  if (!Array.isArray(value) || value.length < 2 || value.length > MAX_MEDICATIONS) return null;
  const result: Medication[] = [];
  for (const item of value) {
    if (!isRecord(item) || typeof item.name !== 'string' || typeof item.dosage !== 'string') return null;
    const name = item.name.trim();
    const dosage = item.dosage.trim();
    if (!name || name.length > 120 || dosage.length > 80) return null;
    result.push({ name, dosage });
  }
  return result;
}

type ProviderOptions = { timeoutMs: number; reasoningEffort?: 'low' };
async function callProvider(
  url: string,
  key: string,
  model: string,
  messages: unknown[],
  options: ProviderOptions,
  provider: 'pollinations' | 'nvidia',
  requestId: string,
  medicationCount: number,
): Promise<string> {
  const requestBody: Record<string, unknown> = {
    model,
    messages,
    temperature: 0.1,
    max_tokens: 1400,
    stream: false,
  };
  // Pollinations rejects provider-specific reasoning parameters on some
  // models. Send reasoning_effort only to NVIDIA, where it is supported.
  if (options.reasoningEffort) requestBody.reasoning_effort = options.reasoningEffort;

  const startedAt = Date.now();
  logEvent('provider_request_started', { requestId, provider, model, timeoutMs: options.timeoutMs, medicationCount });
  const response = await fetch(url, {
    method: 'POST',
    headers: { Authorization: `Bearer ${key}`, 'Content-Type': 'application/json', Accept: 'application/json' },
    body: JSON.stringify(requestBody),
    signal: AbortSignal.timeout(options.timeoutMs),
  });
  if (!response.ok) {
    const rawError = await response.text();
    let detail = '';
    try {
      const parsed: unknown = JSON.parse(rawError);
      if (isRecord(parsed) && isRecord(parsed.error)) {
        const providerError = parsed.error;
        const code = typeof providerError.code === 'string' ? providerError.code : '';
        const type = typeof providerError.type === 'string' ? providerError.type : '';
        const message = typeof providerError.message === 'string' ? providerError.message : '';
        detail = [code, type, message].filter(Boolean).join(':');
      }
    } catch {
      // Never include an arbitrary upstream response body in logs or API output.
    }
    const safeDetail = detail
      .replace(/https?:\/\/\S+/gi, '[url]')
      .replace(/(?:sk|pk)_[A-Za-z0-9_-]{8,}/g, '[redacted]')
      .replace(/[^a-zA-Z0-9_ .,:;()/-]/g, '')
      .slice(0, 160);
    logEvent('provider_http_error', { requestId, provider, model, httpStatus: response.status, durationMs: Date.now() - startedAt, detail: safeDetail || 'no_safe_detail' });
    throw new Error(`http_${response.status}${safeDetail ? `:${safeDetail}` : ''}`);
  }
  logEvent('provider_http_success', { requestId, provider, model, httpStatus: response.status, durationMs: Date.now() - startedAt });
  const payload: unknown = await response.json();
  if (!isRecord(payload) || !Array.isArray(payload.choices)) {
    logEvent('provider_invalid_payload', { requestId, provider, model, durationMs: Date.now() - startedAt, payloadType: typeof payload });
    throw new Error('invalid_response');
  }
  const first = payload.choices[0];
  if (!isRecord(first) || !isRecord(first.message) || typeof first.message.content !== 'string' || !first.message.content.trim()) {
    logEvent('provider_empty_response', { requestId, provider, model, durationMs: Date.now() - startedAt });
    throw new Error('empty_response');
  }
  const content = first.message.content.trim();
  logEvent('provider_response_accepted', { requestId, provider, model, durationMs: Date.now() - startedAt, contentLength: content.length });
  return content;
}

export default async function handler(req: RequestLike, res: ResponseLike): Promise<void> {
  const requestId = randomUUID();
  const requestStartedAt = Date.now();
  logEvent('request_received', { requestId, method: req.method || 'unknown' });
  if (req.method !== 'POST') { sendJson(res, 405, { error: 'method_not_allowed' }); return; }
  if (!requireAppToken(req, res)) return;
  const ip = clientIp(req);
  if (isLimited(ip)) { sendJson(res, 429, { error: 'rate_limited' }); return; }
  const body = parseBody(req);
  if (!isRecord(body)) { sendJson(res, 400, { error: 'invalid_request' }); return; }
  const medications = readMedications(body.medications);
  if (!medications) {
    logEvent('request_rejected', { requestId, reason: 'invalid_medications' });
    sendJson(res, 400, { error: 'invalid_medications', requestId });
    return;
  }
  registerHit(ip);

  const medicationText = medications.map((m, i) => `${i + 1}. ${m.name}${m.dosage ? ` — ${m.dosage}` : ''}`).join('\n');
  const messages = [
    { role: 'system', content: SYSTEM_PROMPT },
    { role: 'user', content: `Medicamentos em uso:\n${medicationText}` },
  ];
  const pollinationsKey = process.env.POLLINATIONS_API_KEY;
  const nvidiaKey = process.env.NVIDIA_API_KEY;
  logEvent('request_validated', { requestId, medicationCount: medications.length, pollinationsConfigured: Boolean(pollinationsKey), nvidiaConfigured: Boolean(nvidiaKey) });

  const providerErrors: Record<string, string> = {};
  if (pollinationsKey) {
    try {
      const content = await callProvider(
        'https://gen.pollinations.ai/v1/chat/completions',
        pollinationsKey,
        process.env.POLLINATIONS_INTERACTIONS_MODEL || 'deepseek/deepseek-v4-flash',
        messages,
        { timeoutMs: 18_000 },
        'pollinations',
        requestId,
        medications.length,
      );
      logEvent('request_succeeded', { requestId, provider: 'pollinations', durationMs: Date.now() - requestStartedAt });
      sendJson(res, 200, { content, provider: 'pollinations', requestId });
      return;
    } catch (error) {
      const code = error instanceof Error ? error.message : 'unknown_error';
      providerErrors.pollinations = code.slice(0, 80);
      logEvent('provider_failed', { requestId, provider: 'pollinations', error: code.slice(0, 160) });
    }
  }
  if (nvidiaKey) {
    try {
      const content = await callProvider(
        'https://integrate.api.nvidia.com/v1/chat/completions',
        nvidiaKey,
        process.env.NVIDIA_INTERACTIONS_MODEL || 'z-ai/glm-5.3-flash',
        messages,
        { timeoutMs: 32_000, reasoningEffort: 'low' },
        'nvidia',
        requestId,
        medications.length,
      );
      logEvent('request_succeeded', { requestId, provider: 'nvidia', durationMs: Date.now() - requestStartedAt });
      sendJson(res, 200, { content, provider: 'nvidia', requestId });
      return;
    } catch (error) {
      const code = error instanceof Error ? error.message : 'unknown_error';
      providerErrors.nvidia = code.slice(0, 80);
      logEvent('provider_failed', { requestId, provider: 'nvidia', error: code.slice(0, 160) });
    }
  }
  if (!pollinationsKey && !nvidiaKey) {
    logEvent('request_failed', { requestId, reason: 'providers_not_configured', durationMs: Date.now() - requestStartedAt });
    sendJson(res, 503, { error: 'ai_provider_not_configured', requestId });
    return;
  }
  logEvent('request_failed', { requestId, reason: 'all_providers_unavailable', durationMs: Date.now() - requestStartedAt, pollinationsError: providerErrors.pollinations || 'not_attempted', nvidiaError: providerErrors.nvidia || 'not_attempted' });
  sendJson(res, 502, { error: 'ai_providers_unavailable', requestId, providers: {
    pollinations: pollinationsKey ? (providerErrors.pollinations || 'not_attempted') : 'not_configured',
    nvidia: nvidiaKey ? (providerErrors.nvidia || 'not_attempted') : 'not_configured',
  } });
}
