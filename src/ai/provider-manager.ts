/// Gerenciador de provedores (spec 7) — o componente central da infra.
///
/// Regras implementadas:
/// - Ordem da cadeia definida SÓ no backend (spec 7.1): Pollinations →
///   NVIDIA → Groq. O cliente nunca escolhe provedor nem envia chave.
/// - Toda falha tentar o PRÓXIMO provedor, sem re-tentar o mesmo (spec 7.2):
///   http_error (qualquer status), invalid_payload, empty_response,
///   network_error e timeout seguem para o próximo candidato.
/// - HTTP 200 sem conteúdo utilizável é falha, não sucesso (spec 7.4).
/// - Sem chave configurada, o provedor é PULADO sem contar como falha.
/// - Limite de tentativas = tamanho da cadeia configurada; não há loop.
///
/// Orçamento de tempo (vercel.json maxDuration = 60 s): 18 + 30 + 10 = 58 s
/// no pior caso (todas as tentativas estouram), deixando ~2 s de margem
/// para overhead. NÃO aumente os timeouts individuais sem revisar o teto.

import type { FetchLike, ProviderConfig, ProviderId } from './contracts.ts';
import { callOpenAiCompatible } from './providers/openai-compatible.ts';
import { logEvent } from './logger.ts';

export interface ChainRequest {
  providers: ProviderConfig[];
  messages: unknown[];
  requestId: string;
  medicationCount: number;
  fetchImpl?: FetchLike;
}

export type ChainResult =
  | { status: 'success'; provider: ProviderId; content: string }
  | { status: 'failed'; errors: Partial<Record<ProviderId, string>> };

export async function runProviderChain(request: ChainRequest): Promise<ChainResult> {
  const errors: Partial<Record<ProviderId, string>> = {};
  for (const config of request.providers) {
    try {
      const content = await callOpenAiCompatible(config, request.messages, {
        requestId: request.requestId,
        medicationCount: request.medicationCount,
        fetchImpl: request.fetchImpl,
      });
      return { status: 'success', provider: config.id, content };
    } catch (error) {
      const code = error instanceof Error ? error.message : 'unknown_error';
      errors[config.id] = code.slice(0, 80);
      logEvent('ai', 'provider_failed', {
        requestId: request.requestId,
        provider: config.id,
        error: code.slice(0, 160),
      });
    }
  }
  return { status: 'failed', errors };
}

/// Base comum da cadeia (spec 7.1): a ordem Pollinations → NVIDIA → Groq é
/// SEMPRE a mesma; modelos e o parâmetro de raciocínio são resolvidos por
/// operação via env (`<PROVEDOR>_<OPERAÇÃO>_MODEL`) com defaults idênticos
/// aos que a conta NVIDIA mantém no catálogo. Provedor sem chave fica fora
/// da cadeia — sem chave não há chamada possível.
function buildChain(
  env: NodeJS.ProcessEnv,
  op: 'INTERACTIONS' | 'SCHEDULE' | 'VISION',
  nvidiaReasoningEffort?: 'low',
): ProviderConfig[] {
  const chain: ProviderConfig[] = [];
  if (env['POLLINATIONS_API_KEY']) {
    chain.push({
      id: 'pollinations',
      url: 'https://gen.pollinations.ai/v1/chat/completions',
      key: env['POLLINATIONS_API_KEY'],
      model:
        op === 'VISION'
          ? env['POLLINATIONS_VISION_MODEL'] || 'openai'
          : env[`POLLINATIONS_${op}_MODEL`] || 'deepseek/deepseek-v4-flash',
      timeoutMs: op === 'VISION' ? 8_000 : 18_000,
    });
  }
  if (env['NVIDIA_API_KEY']) {
    chain.push({
      id: 'nvidia',
      url: 'https://integrate.api.nvidia.com/v1/chat/completions',
      key: env['NVIDIA_API_KEY'],
      model:
        op === 'VISION'
          ? env['NVIDIA_VISION_MODEL'] || 'z-ai/glm-5.3-flash'
          : env[`NVIDIA_${op}_MODEL`] || 'z-ai/glm-5.3-flash',
      timeoutMs: op === 'VISION' ? 12_000 : 30_000,
      reasoningEffort: nvidiaReasoningEffort,
    });
  }
  if (env['GROQ_API_KEY']) {
    chain.push({
      id: 'groq',
      url: 'https://api.groq.com/openai/v1/chat/completions',
      key: env['GROQ_API_KEY'],
      // llama-3.3-70b-versatile foi desativado pela Groq em 08/2026 nos tiers
      // Free/Developer; openai/gpt-oss-120b é o substituto Production oficial.
      // Ajustável por env sem nova versão do app (spec 7.1).
      model:
        op === 'VISION'
          ? env['GROQ_VISION_MODEL'] || 'meta-llama/llama-4-scout-17b-16e-instruct'
          : env[`GROQ_${op}_MODEL`] || 'openai/gpt-oss-120b',
      timeoutMs: op === 'VISION' ? 8_000 : 10_000,
    });
  }
  return chain;
}

/// Monta a cadeia de interações a partir do ambiente (spec 6.1: a ordem é
/// configurável exclusivamente no backend, via env vars de modelo).
export function resolveInteractionsProviders(
  env: NodeJS.ProcessEnv,
): ProviderConfig[] {
  return buildChain(env, 'INTERACTIONS', 'low');
}

/// Cadeia do consultor de horários. Mesma ordem e orçamento de tempo; o
/// reasoning_effort low no NVIDIA é essencial aqui — o glm-5.3-flash sem o
/// parâmetro raciocina ~50 s no prompt real e estoura o slot de 30 s
/// (medido 12/2026; o cliente dá 55 s para a chamada inteira).
export function resolveScheduleProviders(
  env: NodeJS.ProcessEnv,
): ProviderConfig[] {
  return buildChain(env, 'SCHEDULE', 'low');
}

/// Cadeia de visão (leitura do médico da receita quando o OCR não lê o
/// carimbo — `server/ai-doctor-reader.ts`). Orçamento APERTADO de propósito:
/// ela roda DEPOIS do OCR (até 25 s) dentro da mesma função de 60 s
/// (vercel.json), então 8 + 12 + 8 = 28 s no pior caso fecham o teto com
/// margem. Modelos com entrada multimodal: "openai" na Pollinations,
/// glm-5.3-flash na NVIDIA e llama-4-scout na Groq — todos trocáveis por
/// env (`*_VISION_MODEL`) sem redeploy.
export function resolveVisionProviders(
  env: NodeJS.ProcessEnv,
): ProviderConfig[] {
  return buildChain(env, 'VISION', 'low');
}

/// Rótulo PT-BR por provedor para a mensagem de erro do app.
const PROVIDER_LABELS: Record<ProviderId, string> = {
  pollinations: 'Pollinations',
  nvidia: 'NVIDIA',
  groq: 'Groq',
};

/// Mensagem amigável para 502: lista o estado de CADA provedor que o
/// backend reportou (novos provedores aparecem sem mudança no cliente).
/// Códigos técnicos dos provedores são mantidos: ajudam o diagnóstico e
/// não contêm dados médicos nem credenciais.
export function providerFailureMessage(errors: Partial<Record<ProviderId, string>>): string {
  const parts = Object.entries(errors).map(
    ([id, code]) => `${PROVIDER_LABELS[id as ProviderId]}: ${code ?? 'not_attempted'}`,
  );
  if (parts.length === 0) return 'Os provedores de IA estão temporariamente indisponíveis.';
  return `Falha nos provedores (${parts.join('; ')}).`;
}
