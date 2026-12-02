import {
  clientIp, createRateLimiter, parseBody, requireAppToken, sendJson,
  type NodeRequestLike, type NodeResponseLike,
} from '../server/ocr-runtime.ts';

export const config = { runtime: 'nodejs' };

const limiter = createRateLimiter(30);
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
async function callProvider(url: string, key: string, model: string, messages: unknown[]): Promise<string> {
  const response = await fetch(url, {
    method: 'POST',
    headers: { Authorization: `Bearer ${key}`, 'Content-Type': 'application/json', Accept: 'application/json' },
    body: JSON.stringify({ model, messages, temperature: 0.1, max_tokens: 1800, stream: false, reasoning_effort: 'low' }),
    signal: AbortSignal.timeout(45_000),
  });
  if (!response.ok) throw new Error(`upstream_http_${response.status}`);
  const payload: unknown = await response.json();
  if (!isRecord(payload) || !Array.isArray(payload.choices)) throw new Error('invalid_response');
  const first = payload.choices[0];
  if (!isRecord(first) || !isRecord(first.message) || typeof first.message.content !== 'string' || !first.message.content.trim()) {
    throw new Error('empty_response');
  }
  return first.message.content.trim();
}

export default async function handler(req: NodeRequestLike, res: NodeResponseLike): Promise<void> {
  if (req.method !== 'POST') { sendJson(res, 405, { error: 'method_not_allowed' }); return; }
  if (!requireAppToken(req, res)) return;
  const ip = clientIp(req);
  if (limiter.isLimited(ip)) { sendJson(res, 429, { error: 'rate_limited' }); return; }
  const body = parseBody(req);
  if (!isRecord(body)) { sendJson(res, 400, { error: 'invalid_request' }); return; }
  const medications = readMedications(body.medications);
  if (!medications) { sendJson(res, 400, { error: 'invalid_medications' }); return; }
  limiter.register(ip);

  const medicationText = medications.map((m, i) => `${i + 1}. ${m.name}${m.dosage ? ` — ${m.dosage}` : ''}`).join('\n');
  const messages = [
    { role: 'system', content: SYSTEM_PROMPT },
    { role: 'user', content: `Medicamentos em uso:\n${medicationText}` },
  ];
  const pollinationsKey = process.env.POLLINATIONS_API_KEY;
  const nvidiaKey = process.env.NVIDIA_API_KEY;

  if (pollinationsKey) {
    try {
      const content = await callProvider(
        'https://gen.pollinations.ai/v1/chat/completions',
        pollinationsKey,
        process.env.POLLINATIONS_INTERACTIONS_MODEL || 'deepseek/deepseek-v4-flash',
        messages,
      );
      sendJson(res, 200, { content, provider: 'pollinations' });
      return;
    } catch (error) {
      console.warn('[ai-interactions] Pollinations indisponível; acionando fallback');
    }
  }
  if (nvidiaKey) {
    try {
      const content = await callProvider(
        'https://integrate.api.nvidia.com/v1/chat/completions',
        nvidiaKey,
        process.env.NVIDIA_INTERACTIONS_MODEL || 'z-ai/glm-5.3-flash',
        messages,
      );
      sendJson(res, 200, { content, provider: 'nvidia' });
      return;
    } catch (error) {
      console.error('[ai-interactions] fallback NVIDIA indisponível');
    }
  }
  if (!pollinationsKey && !nvidiaKey) {
    sendJson(res, 503, { error: 'ai_provider_not_configured' });
    return;
  }
  sendJson(res, 502, { error: 'ai_providers_unavailable' });
}
