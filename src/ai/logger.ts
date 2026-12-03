/// Observabilidade (spec 12): logs estruturados, um JSON por linha.
///
/// Regra absoluta (spec 10.3): nenhum log contém nome de paciente, nome de
/// medicamento, dosagem, receita, imagem, prompt com dados médicos ou chave
/// de API. Os campos são sempre técnicos (ids, status, durações, códigos).

export type LogFields = Record<string, string | number | boolean | null>;

export function logEvent(scope: string, event: string, fields: LogFields): void {
  console.info(JSON.stringify({ scope, event, ...fields }));
}

/// Redação de dados sensíveis (spec 6/security/secret-redaction): usada
/// antes de qualquer detalhe de erro de upstream virar código de log ou
/// entrar na resposta pública. Mantém apenas caracteres legíveis e curtos
/// (incluindo os colchetes dos placeholders [url]/[redacted]).
export function sanitizeUpstreamDetail(raw: string): string {
  return raw
    .replace(/https?:\/\/\S+/gi, '[url]')
    .replace(/(?:sk|pk)[-_][A-Za-z0-9_-]{8,}/g, '[redacted]')
    .replace(/Bearer\s+\S+/gi, '[redacted]')
    .replace(/[^a-zA-Z0-9_ .,:;()/[\]-]/g, '')
    .slice(0, 160);
}

/// Extrai error.code/type/message de um corpo de erro no formato OpenAI e
/// devolve a linha sanitizada ("code:type:message") ou string vazia quando
/// o corpo não é legível. Nunca devolve o corpo bruto.
export function readOpenAiErrorDetail(rawBody: string): string {
  let parsed: unknown;
  try {
    parsed = JSON.parse(rawBody);
  } catch {
    return '';
  }
  if (typeof parsed !== 'object' || parsed === null || Array.isArray(parsed)) return '';
  const error = (parsed as Record<string, unknown>)['error'];
  if (typeof error !== 'object' || error === null || Array.isArray(error)) return '';
  const providerError = error as Record<string, unknown>;
  const code = typeof providerError['code'] === 'string' ? providerError['code'] : '';
  const type = typeof providerError['type'] === 'string' ? providerError['type'] : '';
  const message = typeof providerError['message'] === 'string' ? providerError['message'] : '';
  return sanitizeUpstreamDetail([code, type, message].filter(Boolean).join(':'));
}
