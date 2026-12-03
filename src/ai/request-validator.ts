/// Validação de entrada (spec 6/validation/request-validator).
///
/// Funções puras e testáveis: rejeitam pedido malformado, excessivamente
/// grande ou fora do contrato antes de qualquer chamada a provedor.

import type { Medication, ScheduleMedication } from './contracts.ts';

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

const MAX_ID_LENGTH = 80;
const MAX_INSTRUCTIONS_LENGTH = 300;
const MAX_TIMES = 12;
const TIME_PATTERN = /^([01]\d|2[0-3]):[0-5]\d$/;

/// Aceita 1..30 medicamentos do consultor com todos os campos do contrato
/// (espelho de AiScheduleMed). Horários devem ser 'HH:MM'; frequencyDays
/// inteiro 1..365; qualquer item inválido rejeita o pedido inteiro — nada
/// é parcialmente aceito (mesma regra de readMedications).
export function readScheduleMedications(value: unknown): ScheduleMedication[] | null {
  if (!Array.isArray(value) || value.length < 1 || value.length > MAX_MEDICATIONS) return null;
  const result: ScheduleMedication[] = [];
  for (const item of value) {
    if (!isRecord(item)) return null;
    const id = typeof item['id'] === 'string' ? item['id'].trim() : '';
    const name = typeof item['name'] === 'string' ? item['name'].trim() : '';
    const dosage = typeof item['dosage'] === 'string' ? item['dosage'].trim() : '';
    const instructions = typeof item['instructions'] === 'string' ? item['instructions'].trim() : '';
    const continuous = item['continuous'];
    const frequencyDays = item['frequencyDays'];
    const timesRaw = item['times'];
    if (!id || id.length > MAX_ID_LENGTH) return null;
    if (!name || name.length > MAX_NAME_LENGTH) return null;
    if (dosage.length > MAX_DOSAGE_LENGTH) return null;
    if (instructions.length > MAX_INSTRUCTIONS_LENGTH) return null;
    if (typeof continuous !== 'boolean') return null;
    if (
      typeof frequencyDays !== 'number' ||
      !Number.isInteger(frequencyDays) ||
      frequencyDays < 1 ||
      frequencyDays > 365
    ) {
      return null;
    }
    if (!Array.isArray(timesRaw) || timesRaw.length > MAX_TIMES) return null;
    const times: string[] = [];
    for (const time of timesRaw) {
      if (typeof time !== 'string' || !TIME_PATTERN.test(time)) return null;
      times.push(time);
    }
    result.push({ id, name, dosage, instructions, times, frequencyDays, continuous });
  }
  return result;
}
