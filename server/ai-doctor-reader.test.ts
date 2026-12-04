import { test } from 'node:test';
import assert from 'node:assert/strict';

import {
  AI_DOCTOR_PROMPT,
  readDoctorWithAi,
  type AiDoctorReadResult,
} from './ai-doctor-reader.ts';
import { resolveVisionProviders } from '../src/ai/provider-manager.ts';

/** Ambiente com as três chaves configuradas (cadeia completa). */
const ENV_COMPLETO: NodeJS.ProcessEnv = {
  POLLINATIONS_API_KEY: 'k-pollinations',
  NVIDIA_API_KEY: 'k-nvidia',
  GROQ_API_KEY: 'k-groq',
};

/** fetchImpl que responde com um corpo OpenAI pronto na N-ésima chamada. */
function fetchOpenAi(
  respostas: Array<{ status: number; body?: unknown }>,
  capturado?: Array<Record<string, unknown>>,
): typeof fetch {
  let call = 0;
  return ((url: unknown, init?: RequestInit) => {
    const index = Math.min(call, respostas.length - 1);
    call += 1;
    capturado?.push(JSON.parse(String(init?.body)) as Record<string, unknown>);
    const { status, body } = respostas[index];
    if (status !== 200) {
      return Promise.resolve({
        ok: false,
        status,
        text: () => Promise.resolve(JSON.stringify(body ?? {})),
      }) as unknown as Response;
    }
    return Promise.resolve({
      ok: true,
      status,
      json: () => Promise.resolve(body),
    }) as unknown as Response;
  }) as typeof fetch;
}

function openAiOk(content: string): { status: number; body: unknown } {
  return { status: 200, body: { choices: [{ message: { content } }] } };
}

const IMAGEM = 'aW1hZ2Vt';

test('prompt pede só o JSON do médico e proíbe invenção', () => {
  assert.match(AI_DOCTOR_PROMPT, /m[eé]dico emissor/);
  assert.match(AI_DOCTOR_PROMPT, /nunca o paciente/);
  assert.match(AI_DOCTOR_PROMPT, /"nome"/);
  assert.match(AI_DOCTOR_PROMPT, /"crm"/);
  assert.match(AI_DOCTOR_PROMPT, /"uf"/);
  assert.match(AI_DOCTOR_PROMPT, /Nao invente/);
});

test('cadeia de visão: ordem, modelos, timeouts e env overrides', () => {
  const chain = resolveVisionProviders(ENV_COMPLETO);
  assert.deepEqual(
    chain.map((p) => p.id),
    ['pollinations', 'nvidia', 'groq'],
  );
  assert.equal(chain[0].model, 'openai');
  assert.equal(chain[1].model, 'z-ai/glm-5.3-flash');
  assert.equal(chain[1].reasoningEffort, 'low');
  assert.equal(chain[2].model, 'meta-llama/llama-4-scout-17b-16e-instruct');
  // Orçamento de tempo: 8 + 12 + 8 = 28 s no pior caso (com OCR 25 s, fecha
  // dentro do maxDuration 60 da função).
  assert.deepEqual(
    chain.map((p) => p.timeoutMs),
    [8_000, 12_000, 8_000],
  );

  const override = resolveVisionProviders({
    ...ENV_COMPLETO,
    NVIDIA_VISION_MODEL: 'nm outra-modelo',
    GROQ_VISION_MODEL: 'groq outro-vision',
    POLLINATIONS_VISION_MODEL: 'poll outro-vision',
  });
  assert.equal(override[0].model, 'poll outro-vision');
  assert.equal(override[1].model, 'nm outra-modelo');
  assert.equal(override[2].model, 'groq outro-vision');

  // Provedor sem chave é pulado, sem falha.
  const soGroq = resolveVisionProviders({ GROQ_API_KEY: 'k' });
  assert.deepEqual(soGroq.map((p) => p.id), ['groq']);
});

test('lê o médico da primeira resposta limpa', async () => {
  const result: AiDoctorReadResult = await readDoctorWithAi({
    image: IMAGEM,
    mimeType: 'image/png',
    env: ENV_COMPLETO,
    fetchImpl: fetchOpenAi([
      openAiOk('{"nome": "Wesley Araújo Duarte", "crm": "12049", "uf": "MA"}'),
    ]),
  });
  assert.deepEqual(result.doctor, {
    nome: 'Wesley Araújo Duarte',
    crm: '12049',
    uf: 'MA',
  });
  assert.deepEqual(result.providerErrors, {});
  assert.equal(result.chainConfigured, true);
});

test('tolera cerca de código e texto ao redor do JSON', async () => {
  const result = await readDoctorWithAi({
    image: IMAGEM,
    mimeType: 'image/png',
    env: ENV_COMPLETO,
    fetchImpl: fetchOpenAi([
      openAiOk(
        'Claro!\n```json\n{"nome": "Dra. Ana Paula Souza", "crm": "987654", "uf": "SP"}\n```',
      ),
    ]),
  });
  assert.deepEqual(result.doctor, {
    nome: 'Dra. Ana Paula Souza',
    crm: '987654',
    uf: 'SP',
  });
});

test('mensagem multimodal: texto + imagem data URI no formato certo', async () => {
  const corpos: Array<Record<string, unknown>> = [];
  await readDoctorWithAi({
    image: IMAGEM,
    mimeType: 'image/jpeg',
    env: ENV_COMPLETO,
    fetchImpl: fetchOpenAi([openAiOk('{}')], corpos),
  });
  assert.equal(corpos.length, 1);
  assert.equal(corpos[0]['model'], 'openai'); // 1º provedor da cadeia
  const content = (corpos[0]['messages'] as Array<Record<string, unknown>>)[0][
    'content'
  ] as Array<Record<string, unknown>>;
  assert.equal(content[0]['type'], 'text');
  assert.match(String(content[0]['text']), /m[eé]dico emissor/);
  assert.equal(content[1]['type'], 'image_url');
  assert.match(
    String((content[1]['image_url'] as Record<string, string>)['url']),
    /^data:image\/jpeg;base64,aW1hZ2Vt$/,
  );
});

test('campos implausíveis são descartados campo a campo', async () => {
  // Nome de uma palavra (implausível) e CRM de 9 dígitos: sobra só a UF.
  const result = await readDoctorWithAi({
    image: IMAGEM,
    mimeType: 'image/png',
    env: ENV_COMPLETO,
    fetchImpl: fetchOpenAi([
      openAiOk('{"nome": "WESLEY", "crm": "123456789", "uf": "ma"}'),
    ]),
  });
  assert.deepEqual(result.doctor, { nome: '', crm: '', uf: 'MA' });
});

test('resposta sem nenhum campo válido vira null com código do provedor', async () => {
  const result = await readDoctorWithAi({
    image: IMAGEM,
    mimeType: 'image/png',
    env: ENV_COMPLETO,
    fetchImpl: fetchOpenAi([openAiOk('{"nome": "X", "crm": "12", "uf": "BRA"}')]),
  });
  assert.equal(result.doctor, null);
  assert.deepEqual(result.providerErrors, { pollinations: 'no_valid_field' });
});

test('resposta sem JSON utilizável vira null com código do provedor', async () => {
  const result = await readDoctorWithAi({
    image: IMAGEM,
    mimeType: 'image/png',
    env: ENV_COMPLETO,
    fetchImpl: fetchOpenAi([openAiOk('Desculpe, não consegui ler.')]),
  });
  assert.equal(result.doctor, null);
  assert.deepEqual(result.providerErrors, { pollinations: 'unusable_json' });
});

test('primeiro provedor falha, segundo responde com o médico', async () => {
  const result = await readDoctorWithAi({
    image: IMAGEM,
    mimeType: 'image/png',
    env: ENV_COMPLETO,
    fetchImpl: fetchOpenAi([
      { status: 500, body: { error: { message: 'overloaded' } } },
      openAiOk('{"nome": "João Silva", "crm": "123456", "uf": "SP"}'),
    ]),
  });
  assert.deepEqual(result.doctor, { nome: 'João Silva', crm: '123456', uf: 'SP' });
});

test('todos os provedores falham: null + códigos sanitizados', async () => {
  const result = await readDoctorWithAi({
    image: IMAGEM,
    mimeType: 'image/png',
    env: ENV_COMPLETO,
    fetchImpl: fetchOpenAi([
      { status: 429, body: {} },
      { status: 502, body: {} },
      { status: 500, body: {} },
    ]),
  });
  assert.equal(result.doctor, null);
  assert.deepEqual(Object.keys(result.providerErrors).sort(), [
    'groq',
    'nvidia',
    'pollinations',
  ]);
  for (const code of Object.values(result.providerErrors)) {
    assert.match(code ?? '', /^http_\d/);
  }
});

test('falha de rede vira null, nunca exceção', async () => {
  const fetchImpl: typeof fetch = () => Promise.reject(new Error('boom'));
  const result = await readDoctorWithAi({
    image: IMAGEM,
    mimeType: 'image/png',
    env: ENV_COMPLETO,
    fetchImpl,
  });
  assert.equal(result.doctor, null);
  assert.deepEqual(Object.keys(result.providerErrors).sort(), [
    'groq',
    'nvidia',
    'pollinations',
  ]);
});

test('sem nenhuma chave configurada: cadeia vazia, nada tentado', async () => {
  const result = await readDoctorWithAi({
    image: IMAGEM,
    mimeType: 'image/png',
    env: {},
    fetchImpl: fetchOpenAi([openAiOk('{}')]),
  });
  assert.equal(result.doctor, null);
  assert.deepEqual(result.providerErrors, {});
  assert.equal(result.chainConfigured, false);
});

test('nome plausível de pessoa passa — conferência é no app', async () => {
  // Nome completo de paciente é plausível demais para rejeitar por regex:
  // a conferência do usuário no formulário é a barreira final (regra do app).
  const result = await readDoctorWithAi({
    image: IMAGEM,
    mimeType: 'image/png',
    env: ENV_COMPLETO,
    fetchImpl: fetchOpenAi([
      openAiOk('{"nome": "Thiago Henrique Bezerra", "crm": "", "uf": ""}'),
    ]),
  });
  assert.deepEqual(result.doctor, {
    nome: 'Thiago Henrique Bezerra',
    crm: '',
    uf: '',
  });
});
