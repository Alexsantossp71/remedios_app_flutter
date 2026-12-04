/**
 * Leitura do médico emissor por IA de visão — fallback do OCR da receita.
 *
 * O Tesseract deixa de ver o médico quando a identificação é carimbo e
 * assinatura à mão: essa região não vira texto, e `extractReceitaDoctor`
 * devolve null sem inventar nada (regra de ouro do parser). Para essas
 * receitas, este módulo envia a MESMA imagem pela cadeia de provedores do
 * projeto (`src/ai/provider-manager.ts` — a MESMA roda em produção para
 * interações e consultor de horários, com as chaves da Vercel) com um
 * pedido estrito: só o JSON do médico, só o que estiver legível.
 *
 * Regras de segurança:
 * - Nunca lança: qualquer falha (sem chave configurada, rede, timeout,
 *   resposta estranha, dados implausíveis) devolve doctor null e a leitura
 *   segue como antes — o usuário confere e preenche "Quem receitou" à mão.
 * - Validação por campo, com os mesmos critérios do parser determinístico:
 *   nome precisa passar por `isPlausibleDoctorName`, CRM fica entre 3 e 8
 *   dígitos, UF tem exatamente 2 letras. Só devolve médico com AO MENOS um
 *   campo válido — alucinação total vira null.
 * - A imagem vai aos provedores de IA contratados pelo projeto, com o
 *   consentimento do fluxo e o aviso de privacidade (LGPD) atualizados.
 * - Os códigos de falha por provedor voltam em `providerErrors` (mesmos
 *   códigos sanitizados da cadeia) para a sonda `debugAi` do endpoint.
 */

import { randomUUID } from 'node:crypto';

import { isPlausibleDoctorName, type ReceitaDoctor } from './parse-receita.ts';
import {
  resolveVisionProviders,
  runProviderChain,
} from '../src/ai/provider-manager.ts';
import type { ProviderId } from '../src/ai/contracts.ts';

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
  /** Ambiente com as chaves (padrão: `process.env`). Injetável em testes. */
  env?: NodeJS.ProcessEnv;
  /** Injetável para testes (a cadeia repassa ao adaptador OpenAI). */
  fetchImpl?: typeof fetch;
  /** Id de correlação dos logs (padrão: UUID novo). */
  requestId?: string;
}

export interface AiDoctorReadResult {
  /** Médico validado — ou null quando nada utilizável saiu da cadeia. */
  doctor: ReceitaDoctor | null;
  /** Código sanitizado por provedor tentado (vazio quando houve sucesso). */
  providerErrors: Partial<Record<ProviderId, string>>;
  /** true quando havia pelo menos um provedor configurado na cadeia. */
  chainConfigured: boolean;
}

/**
 * Pede à IA de visão a identificação do médico e devolve o resultado
 * validado. Quem decide se o resultado entra na resposta continua sendo o
 * chamador (o endpoint só preenche `medico` quando o OCR não leu nada).
 */
export async function readDoctorWithAi(
  options: AiDoctorReaderOptions,
): Promise<AiDoctorReadResult> {
  const env = options.env ?? process.env;
  const chain = resolveVisionProviders(env);
  if (chain.length === 0) {
    return { doctor: null, providerErrors: {}, chainConfigured: false };
  }

  const messages = [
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
  ];

  let result;
  try {
    result = await runProviderChain({
      providers: chain,
      messages,
      requestId: options.requestId ?? randomUUID(),
      medicationCount: 0,
      fetchImpl: options.fetchImpl,
    });
  } catch (err) {
    // A cadeia já captura falhas por provedor; guard extra para não haver
    // caminho de erro que derrube a leitura da receita.
    console.warn(
      '[ai-doctor-reader] falha inesperada na cadeia:',
      err instanceof Error ? err.message : String(err),
    );
    return { doctor: null, providerErrors: {}, chainConfigured: true };
  }

  if (result.status !== 'success') {
    console.warn(
      `[ai-doctor-reader] cadeia sem sucesso: ${Object.entries(result.errors)
        .map(([id, code]) => `${id}=${code}`)
        .join('; ') || 'nenhum provedor tentado'}`,
    );
    return {
      doctor: null,
      providerErrors: result.errors,
      chainConfigured: true,
    };
  }

  const parsed = parseDoctorJson(result.content);
  if (parsed === null) {
    console.warn(
      `[ai-doctor-reader] resposta sem JSON utilizável (${result.provider})`,
    );
    return {
      doctor: null,
      providerErrors: { [result.provider]: 'unusable_json' },
      chainConfigured: true,
    };
  }
  const doctor = sanitizeDoctor(parsed);
  if (doctor === null) {
    console.warn(
      `[ai-doctor-reader] IA não devolveu campo válido (${result.provider})`,
    );
    return {
      doctor: null,
      providerErrors: { [result.provider]: 'no_valid_field' },
      chainConfigured: true,
    };
  }
  console.log(
    `[ai-doctor-reader] médico lido por IA (${result.provider}): ` +
      `${doctor.nome || '(sem nome)'} CRM ${doctor.crm || '(sem CRM)'}/${doctor.uf || '(sem UF)'}`,
  );
  return { doctor, providerErrors: {}, chainConfigured: true };
}

/** Recorta o primeiro objeto JSON do texto (tolera cercas ```json). */
function parseDoctorJson(content: string): Record<string, unknown> | null {
  const text = content.replaceAll(/```(?:json)?/gi, '').trim();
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
