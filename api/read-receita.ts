/**
 * Leitura de receituário médico por OCR local (Tesseract.js).
 *
 * Mesma arquitetura da leitura do cartão de plano (`api/read-card.ts`): a
 * imagem é processada dentro da função e o texto vira medicamentos através
 * de regex determinísticas (`server/parse-receita.ts`) — sem chave de API,
 * sem terceiros, sem alucinação.
 *
 * Runtime de OCR compartilhado: `server/ocr-runtime.ts`. Contrato e
 * limitações de formato (assinatura Express, body desserializado) também
 * valem aqui — ver o cabeçalho de read-card.ts.
 *
 * Contrato:
 *   POST { "image": "<base64>", "mimeType": "image/jpeg|png|webp" }
 *   200  { "content": "<JSON com medicamentos + medico + rawText>",
 *          "model": "tesseract-ocr | tesseract-ocr+ia-medico" }
 *   400  { "error": "invalid_request" }
 *   405  { "error": "method_not_allowed" }
 *   413  { "error": "image_too_large" }
 *   429  { "error": "rate_limited" }
 *   502  { "error": "unreadable" }
 *
 * Quando o OCR não identifica o médico (carimbo/assinatura à mão não vira
 * texto), a função chama a IA de visão do projeto sobre a MESMA imagem
 * (`server/ai-doctor-reader.ts`) antes de devolver `medico: null`. Falha de
 * IA degrada para o comportamento anterior — nunca derruba a leitura. Isso
 * soma ao prazo da função: vercel.json fixa maxDuration 60 para este route.
 */

import { parseReceitaText } from '../server/parse-receita.ts';
import { readDoctorWithAi } from '../server/ai-doctor-reader.ts';
import {
  clientIp,
  createRateLimiter,
  parseBody,
  recognizeText,
  requireAppToken,
  sendJson,
  type NodeRequestLike,
  type NodeResponseLike,
} from '../server/ocr-runtime.ts';

// Tesseract precisa de Node (usa fs e WASM), não roda no runtime Edge.
export const config = { runtime: 'nodejs' };

// ~4 MB de imagem => ~5,6 MiB em base64 + teto de segurança.
const MAX_BASE64_LENGTH = 6 * 1024 * 1024;
const ALLOWED_MIME = new Set(['image/jpeg', 'image/png', 'image/webp']);
const DAILY_LIMIT_PER_IP = 10;

const rateLimiter = createRateLimiter(DAILY_LIMIT_PER_IP);

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === 'object' && value !== null;
}

export default async function handler(
  req: NodeRequestLike,
  res: NodeResponseLike,
): Promise<void> {
  if (req.method !== 'POST') {
    sendJson(res, 405, { error: 'method_not_allowed' });
    return;
  }

  // P2-7: rejeita chamadas sem X-App-Token (filtro de crawlers).
  if (!requireAppToken(req, res)) return;

  const ip = clientIp(req);
  if (rateLimiter.isLimited(ip)) {
    sendJson(res, 429, { error: 'rate_limited' });
    return;
  }

  const payload = parseBody(req);
  if (!isRecord(payload)) {
    sendJson(res, 400, { error: 'invalid_request' });
    return;
  }

  const image = payload.image;
  const mimeType = payload.mimeType;
  if (
    typeof image !== 'string' ||
    image.length === 0 ||
    typeof mimeType !== 'string' ||
    !ALLOWED_MIME.has(mimeType)
  ) {
    sendJson(res, 400, { error: 'invalid_request' });
    return;
  }
  if (image.length > MAX_BASE64_LENGTH) {
    sendJson(res, 413, { error: 'image_too_large' });
    return;
  }

  rateLimiter.register(ip);

  let rawText: string;
  try {
    rawText = (await recognizeText(image, mimeType, 'read-receita')).text;
  } catch (err) {
    console.error(
      '[read-receita] OCR falhou:',
      err instanceof Error ? err.message : String(err),
    );
    sendJson(res, 502, { error: 'unreadable' });
    return;
  }

  // Texto vazio (foto sem nada legível) não é erro: a lista vai vazia e o
  // cliente Dart já mostra "não encontrei medicamentos, tente outra foto".
  const receita = parseReceitaText(rawText);

  // Carimbo e assinatura à mão não viram texto no OCR: quando o parser não
  // achou o médico, a IA de visão do projeto tenta ler a identificação na
  // MESMA imagem (readDoctorWithAi nunca lança — falha vira null e a
  // resposta segue com medico: null, o comportamento de antes da IA).
  let model = 'tesseract-ocr';
  if (receita.medico === null) {
    const aiDoctor = await readDoctorWithAi({ image, mimeType });
    if (aiDoctor !== null) {
      receita.medico = aiDoctor;
      model = 'tesseract-ocr+ia-medico';
    }
  }

  sendJson(res, 200, {
    content: JSON.stringify(receita),
    model,
  });
}
