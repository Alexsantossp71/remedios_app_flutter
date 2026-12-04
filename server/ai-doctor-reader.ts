/**
 * Leitura do médico emissor por IA de visão — fallback do OCR da receita.
 *
 * O Tesseract deixa de ver o médico quando a identificação é carimbo e
 * assinatura à mão: essa região não vira texto, e `extractReceitaDoctor`
 * devolve null sem inventar nada (regra de ouro do parser). Para essas
 * receitas, este módulo envia a MESMA imagem ao proxy de IA do projeto
 * (`remedios-ai-proxy`) com um pedido estrito: só o JSON do médico, só o
 * que estiver legível, nada inferido.
 *
 * Regras de segurança:
 * - Nunca lança: qualquer falha (rede, timeout, resposta estranha, dados
 *   implausíveis) devolve null e a leitura segue como hoje — o usuário
 *   confere e preenche "Quem receitou" à mão.
 * - Validação por campo, com os mesmos critérios do parser determinístico:
 *   nome precisa passar por `isPlausibleDoctorName`, CRM fica entre 3 e 8
 *   dígitos, UF tem exatamente 2 letras. Só devolve médico com AO MENOS um
 *   campo válido — alucinação total vira null.
 * - A imagem vai ao proxy de IA contratado pelo projeto (primeira parte do
 *   app). O consentimento do fluxo e o aviso de privacidade (LGPD)
 *   mencionam essa possibilidade.
 */

import {
  isPlausibleDoctorName,
  type ReceitaDoctor,
} from './parse-receita.ts';

/** Proxy de IA do projeto (mesmo usado pelo consultor e interações). */
export const DEFAULT_AI_PROXY_URL =
  'https://remedios-ai-proxy.alexsantossp71.workers.dev';

/**
 * Origem autorizada pelo proxy para chamadas servidor-a-servidor (a mesma
 * `nativeOrigin` do app — `lib/core/app_identity.dart`). Sem ela o proxy
 * responde 403 "Origem não autorizada".
 */
export const AI_PROXY_ORIGIN = 'https://alexsantossp71-lgtm.github.io';

/** Modelo multimodal padrão: rápido, aceita imagem e `reasoning_effort`. */
export const DEFAULT_AI_MODEL = 'z-ai/glm-5.3-flash';

/** Teto da chamada de IA: perto de 4 s medido; 15 s cobre picos sem
 * comprometer o orçamento total da função (vercel.json maxDuration 60). */
const DEFAULT_TIMEOUT_MS = 15_000;

export const AI_DOCTOR_PROMPT =
  'Você está lendo a foto de uma receita médica brasileira. Identifique ' +
  'APENAS o médico emissor — o profissional que assinou ou carimbou ' +
  '(nome e CRM), nunca o paciente.\n' +
  'Responda SOMENTE com um objeto JSON, sem texto fora dele:\n' +
  '{"nome": "<nome do medico>", "crm": "<numero do CRM, so digitos>", ' +
  '"uf": "<UF com 2 letras>"}\n' +
  'Use "" em qualquer campo que nao esteja legivel. Nao invente dados.';

export interface AiDoctorReaderOptions {
  /** Imagem em base64 puro (a mesma recebida pelo endpoint). */
  image: string;
  mimeType: string;
  /** Sobrescreve o proxy (padrão: env `RECEITA_AI_PROXY_URL` ou o fixo). */
  proxyUrl?: string;
  model?: string;
  timeoutMs?: number;
  /** Injetável para testes. */
  fetchImpl?: typeof fetch;
}

/**
 * Pede à IA de visão a identificação do médico e devolve o resultado
 * validado — ou null quando não houver nada utilizável. Quem decide se o
 * resultado entra na resposta continua sendo o chamador (o endpoint só
 * preenche `medico` quando o OCR não leu nada).
 */
export async function readDoctorWithAi(
  options: AiDoctorReaderOptions,
): Promise<ReceitaDoctor | null> {
  const proxyUrl = (
    options.proxyUrl ??
    process.env.RECEITA_AI_PROXY_URL ??
    DEFAULT_AI_PROXY_URL
  ).trim();
  const model = (options.model ?? DEFAULT_AI_MODEL).trim();
  const timeoutMs = options.timeoutMs ?? DEFAULT_TIMEOUT_MS;
  const doFetch = options.fetchImpl ?? ((...args) => globalThis.fetch(...args));

  try {
    const response = await doFetch(`${proxyUrl}/v1/chat/completions`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Accept: 'application/json',
        Origin: AI_PROXY_ORIGIN,
      },
      signal: AbortSignal.timeout(timeoutMs),
      body: JSON.stringify({
        model,
        messages: [
          {
            role: 'user',
            content: [
              { type: 'text', text: AI_DOCTOR_PROMPT },
              {
                type: 'image_url',
                image_url: {
                  url: `data:${options.mimeType};base64,${options.image}`,
                },
              },
            ],
          },
        ],
        max_tokens: 1200,
        temperature: 0.2,
        reasoning_effort: 'low',
      }),
    });
    if (!response.ok) {
      console.warn(
        `[ai-doctor-reader] proxy respondeu ${response.status} — seguindo sem médico por IA`,
      );
      return null;
    }

    const body: unknown = await response.json();
    const content = extractMessageContent(body);
    if (content === null) return null;

    const parsed = parseDoctorJson(content);
    if (parsed === null) {
      console.warn(
        '[ai-doctor-reader] resposta sem JSON utilizável — seguindo sem médico por IA',
      );
      return null;
    }
    const doctor = sanitizeDoctor(parsed);
    if (doctor === null) {
      console.warn(
        '[ai-doctor-reader] IA não devolveu campo válido — seguindo sem médico por IA',
      );
      return null;
    }
    console.log(
      `[ai-doctor-reader] médico lido por IA: ${doctor.nome || '(sem nome)'} ` +
        `CRM ${doctor.crm || '(sem CRM)'}/${doctor.uf || '(sem UF)'}`,
    );
    return doctor;
  } catch (err) {
    console.warn(
      '[ai-doctor-reader] falha na leitura por IA:',
      err instanceof Error ? err.message : String(err),
    );
    return null;
  }
}

/** `choices[0].message.content` como string; null quando ausente/vazio. */
function extractMessageContent(body: unknown): string | null {
  if (typeof body !== 'object' || body === null) return null;
  const choices = (body as { choices?: unknown }).choices;
  if (!Array.isArray(choices) || choices.length === 0) return null;
  const message = (choices[0] as { message?: unknown }).message;
  if (typeof message !== 'object' || message === null) return null;
  const content = (message as { content?: unknown }).content;
  if (typeof content !== 'string' || content.trim() === '') return null;
  return content;
}

/** Recorta o primeiro objeto JSON do texto (tolera cercas ```json). */
function parseDoctorJson(content: string): Record<string, unknown> | null {
  const text = content
    .replaceAll(/```(?:json)?/gi, '')
    .trim();
  const start = text.indexOf('{');
  const end = text.lastIndexOf('}');
  if (start === -1 || end <= start) return null;
  try {
    const decoded: unknown = JSON.parse(text.slice(start, end + 1));
    if (typeof decoded !== 'object' || decoded === null) return null;
    return decoded as Record<string, unknown>;
  } catch {
    return null;
  }
}

function stringField(record: Record<string, unknown>, key: string): string {
  const value = record[key];
  if (typeof value !== 'string') return '';
  return value.trim();
}

/** Valida cada campo com os critérios do parser; null sem campo válido. */
function sanitizeDoctor(record: Record<string, unknown>): ReceitaDoctor | null {
  const rawNome = stringField(record, 'nome');
  const nome = isPlausibleDoctorName(rawNome) ? rawNome : '';

  const crmDigits = stringField(record, 'crm').replace(/\D/g, '');
  const crm = crmDigits.length >= 3 && crmDigits.length <= 8 ? crmDigits : '';

  const rawUf = stringField(record, 'uf').toUpperCase();
  const uf = /^[A-Z]{2}$/.test(rawUf) ? rawUf : '';

  if (nome === '' && crm === '' && uf === '') return null;
  return { nome, crm, uf };
}
