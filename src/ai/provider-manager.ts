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

/// Monta a cadeia de interações a partir do ambiente (spec 6.1: a ordem é
/// configurável exclusivamente no backend, via env vars de modelo). Provedor
/// sem chave entra fora da cadeia — sem chave não há chamada possível.
export function resolveInteractionsProviders(
  env: NodeJS.ProcessEnv,
): ProviderConfig[] {
  const chain: ProviderConfig[] = [];
  if (env['POLLINATIONS_API_KEY']) {
    chain.push({
      id: 'pollinations',
      url: 'https://gen.pollinations.ai/v1/chat/completions',
      key: env['POLLINATIONS_API_KEY'],
      model: env['POLLINATIONS_INTERACTIONS_MODEL'] || 'deepseek/deepseek-v4-flash',
      timeoutMs: 18_000,
    });
  }
  if (env['NVIDIA_API_KEY']) {
    chain.push({
      id: 'nvidia',
      url: 'https://integrate.api.nvidia.com/v1/chat/completions',
      key: env['NVIDIA_API_KEY'],
      model: env['NVIDIA_INTERACTIONS_MODEL'] || 'z-ai/glm-5.3-flash',
      timeoutMs: 30_000,
      reasoningEffort: 'low',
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
      model: env['GROQ_INTERACTIONS_MODEL'] || 'openai/gpt-oss-120b',
      timeoutMs: 10_000,
    });
  }
  return chain;
}
