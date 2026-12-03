/// Validação de entrada (spec 6/validation/request-validator).
///
/// Funções puras e testáveis: rejeitam pedido malformado, excessivamente
/// grande ou fora do contrato antes de qualquer chamada a provedor.

import type { Medication } from './contracts.ts';

export function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === 'object' && value !== null && !Array.isArray(value);
}

export const MAX_MEDICATIONS = 30;
const MAX_NAME_LENGTH = 120;
const MAX_DOSAGE_LENGTH = 80;

/// Aceita 2..30 medicamentos com name/dosage strings limitadas. Qualquer
/// item inválido rejeita o pedido inteiro — nada é parcialmente aceito.
export function readMedications(value: unknown): Medication[] | null {
  if (!Array.isArray(value) || value.length < 2 || value.length > MAX_MEDICATIONS) return null;
  const result: Medication[] = [];
  for (const item of value) {
    if (!isRecord(item) || typeof item['name'] !== 'string' || typeof item['dosage'] !== 'string') return null;
    const name = item['name'].trim();
    const dosage = item['dosage'].trim();
    if (!name || name.length > MAX_NAME_LENGTH || dosage.length > MAX_DOSAGE_LENGTH) return null;
    result.push({ name, dosage });
  }
  return result;
}

/// Corpo pode chegar como string (alguns runtimes) ou objeto já parseado.
export function parseJsonBody(req: { body?: unknown }): unknown {
  if (typeof req.body !== 'string') return req.body;
  try {
    return JSON.parse(req.body);
  } catch {
    return null;
  }
}
