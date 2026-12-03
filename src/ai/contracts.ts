/// Contratos compartilhados da infraestrutura de IA do backend.
///
/// Estrutura-alvo do spec (seção 6): contratos explícitos entre endpoint,
/// gerenciador de provedores e adaptadores. Nenhum tipo aqui carrega dados
/// médicos — só metadados técnicos (ids, urls, modelos, timeouts).

export type ProviderId = 'pollinations' | 'nvidia' | 'groq';

export type Medication = { name: string; dosage: string };

/// Medicamento no formato do consultor de horários (espelho de
/// AiScheduleMed em lib/services/ai/ai_models.dart). O id é estável e é
/// referenciado na resposta do modelo; `times` são 'HH:MM'.
export type ScheduleMedication = {
  id: string;
  name: string;
  dosage: string;
  instructions: string;
  times: string[];
  frequencyDays: number;
  continuous: boolean;
};

/// Configuração de um provedor na cadeia de fallback. A ordem da cadeia é
/// definida pelo backend (spec 7.1) — o cliente Flutter nunca escolhe.
export interface ProviderConfig {
  id: ProviderId;
  url: string;
  key: string;
  model: string;
  timeoutMs: number;
  /// Parâmetro específico de provedor. Só é enviado quando definido —
  /// Pollinations rejeita reasoning_effort em alguns modelos; NVIDIA e
  /// Groq (gpt-oss) aceitam.
  reasoningEffort?: 'low';
}

/// Registro técnico de uma tentativa: nunca contém nome de medicamento,
/// dosagem ou conteúdo de prompt (spec 10.3).
export interface ProviderAttempt {
  id: ProviderId;
  model: string;
  httpStatus?: number;
  durationMs: number;
  outcome:
    | 'accepted'
    | 'http_error'
    | 'invalid_payload'
    | 'empty_response'
    | 'network_error'
    | 'timeout';
  /// Código sanitizado (sem corpo bruto do upstream, sem chaves, sem URLs).
  detail?: string;
}

export type FetchLike = typeof fetch;
