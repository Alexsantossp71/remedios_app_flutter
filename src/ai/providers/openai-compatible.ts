/// Adaptador para APIs de provedores no formato OpenAI chat completions
/// (Pollinations, NVIDIA e Groq usam esse formato — spec 8.1).
///
/// Responsabilidades (spec 5.2 camada 5): montar o corpo, controlar o
/// timeout INDIVIDUAL da tentativa, classificar a falha (http_error /
/// invalid_payload / empty_response / network_error / timeout) e registrar
/// logs técnicos sanitizados. HTTP 200 sem conteúdo NÃO é sucesso (spec 7.4).

import type { FetchLike, ProviderAttempt, ProviderConfig } from '../contracts.ts';
import { logEvent, readOpenAiErrorDetail } from '../logger.ts';

export interface CallContext {
  requestId: string;
  medicationCount: number;
  fetchImpl?: FetchLike;
}

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === 'object' && value !== null && !Array.isArray(value);
}

function isAbortError(error: unknown): boolean {
  return error instanceof Error && error.name === 'AbortError';
}

export async function callOpenAiCompatible(
  config: ProviderConfig,
  messages: unknown[],
  context: CallContext,
): Promise<string> {
  const { requestId, medicationCount } = context;
  const doFetch = context.fetchImpl ?? fetch;
  const startedAt = Date.now();

  const requestBody: Record<string, unknown> = {
    model: config.model,
    messages,
    temperature: 0.1,
    // 12/2026: os modelos de raciocínio (deepseek-v4-flash da Pollinations,
    // glm-5.3-flash da NVIDIA) queimam centenas de tokens ANTES do JSON; com
    // 1400, o consultor de horários voltava truncado no meio do JSON
    // ("...com água, e") e o app caía em "A IA não devolveu os dados no
    // formato esperado". 4000 cobre raciocínio pesado + JSON de até 30
    // medicamentos; o teto de TEMPO continua sendo o timeout individual.
    max_tokens: 4000,
    stream: false,
  };
  // Parâmetro específico de provedor: só vai quando configurado (Pollinations
  // rejeita reasoning_effort em parte dos modelos).
  if (config.reasoningEffort) requestBody['reasoning_effort'] = config.reasoningEffort;

  logEvent('ai', 'provider_request_started', {
    requestId,
    provider: config.id,
    model: config.model,
    timeoutMs: config.timeoutMs,
    medicationCount,
  });

  let response: Response;
  try {
    response = await doFetch(config.url, {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${config.key}`,
        'Content-Type': 'application/json',
        Accept: 'application/json',
      },
      body: JSON.stringify(requestBody),
      signal: AbortSignal.timeout(config.timeoutMs),
    });
  } catch (error) {
    const attempt: ProviderAttempt = {
      id: config.id,
      model: config.model,
      durationMs: Date.now() - startedAt,
      outcome: isAbortError(error) ? 'timeout' : 'network_error',
      detail: error instanceof Error ? error.name : 'unknown',
    };
    logEvent('ai', 'provider_network_failure', {
      requestId,
      provider: attempt.id,
      model: attempt.model,
      durationMs: attempt.durationMs,
      outcome: attempt.outcome,
    });
    throw new Error(`${attempt.outcome}:${attempt.detail ?? ''}`);
  }

  if (!response.ok) {
    let rawError = '';
    try {
      rawError = await response.text();
    } catch {
      // corpo ilegível: segue com detalhe vazio
    }
    const detail = readOpenAiErrorDetail(rawError);
    const attempt: ProviderAttempt = {
      id: config.id,
      model: config.model,
      httpStatus: response.status,
      durationMs: Date.now() - startedAt,
      outcome: 'http_error',
      detail: detail || 'no_safe_detail',
    };
    logEvent('ai', 'provider_http_error', {
      requestId,
      provider: attempt.id,
      model: attempt.model,
      httpStatus: attempt.httpStatus ?? null,
      durationMs: attempt.durationMs,
      detail: attempt.detail ?? null,
    });
    throw new Error(`http_${response.status}${attempt.detail && attempt.detail !== 'no_safe_detail' ? `:${attempt.detail}` : ''}`);
  }

  logEvent('ai', 'provider_http_success', {
    requestId,
    provider: config.id,
    model: config.model,
    httpStatus: response.status,
    durationMs: Date.now() - startedAt,
  });

  let payload: unknown;
  try {
    payload = await response.json();
  } catch {
    logEvent('ai', 'provider_invalid_payload', {
      requestId,
      provider: config.id,
      model: config.model,
      durationMs: Date.now() - startedAt,
      payloadType: 'unparseable',
    });
    throw new Error('invalid_response');
  }
  if (!isRecord(payload) || !Array.isArray(payload['choices'])) {
    logEvent('ai', 'provider_invalid_payload', {
      requestId,
      provider: config.id,
      model: config.model,
      durationMs: Date.now() - startedAt,
      payloadType: typeof payload,
    });
    throw new Error('invalid_response');
  }
  const choices = payload['choices'] as unknown[];
  const first = choices[0];
  if (
    !isRecord(first) ||
    !isRecord(first['message']) ||
    typeof first['message']['content'] !== 'string' ||
    !(first['message']['content'] as string).trim()
  ) {
    logEvent('ai', 'provider_empty_response', {
      requestId,
      provider: config.id,
      model: config.model,
      durationMs: Date.now() - startedAt,
    });
    throw new Error('empty_response');
  }
  const content = (first['message']['content'] as string).trim();
  // 12/2026: resposta cortada por orçamento de tokens (finish_reason =
  // length) chega como HTTP 200 com texto válido, mas o JSON vem quebrado
  // no meio e o app falha no parse ("formato esperado"). JSON truncado é
  // FALHA — cai no próximo provedor em vez de enganar o cliente; JSON que
  // aparenta estar fechado (termina com '}') é aceito mesmo com length.
  if (first['finish_reason'] === 'length' && !content.endsWith('}')) {
    logEvent('ai', 'provider_truncated_response', {
      requestId,
      provider: config.id,
      model: config.model,
      durationMs: Date.now() - startedAt,
      contentLength: content.length,
    });
    throw new Error('truncated_response');
  }
  logEvent('ai', 'provider_response_accepted', {
    requestId,
    provider: config.id,
    model: config.model,
    durationMs: Date.now() - startedAt,
    contentLength: content.length,
  });
  return content;
}
