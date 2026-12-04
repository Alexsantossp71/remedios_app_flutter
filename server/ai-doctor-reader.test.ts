import { test } from 'node:test';
import assert from 'node:assert/strict';

import {
  AI_DOCTOR_PROMPT,
  readDoctorWithAi,
  type AiDoctorReaderOptions,
} from './ai-doctor-reader.ts';

/** Response mínimo para os stubs de fetch (só o que o leitor consome). */
function fetchOk(content: unknown): ReturnType<typeof fetch> {
  const payload =
    typeof content === 'string'
      ? { choices: [{ message: { content } }] }
      : content;
  return Promise.resolve({
    ok: true,
    status: 200,
    json: () => Promise.resolve(payload),
  }) as unknown as ReturnType<typeof fetch>;
}

/** fetchImpl funcional que devolve a resposta pronta de fetchOk. */
function fetchReturning(content: unknown): typeof fetch {
  return (() => fetchOk(content)) as unknown as typeof fetch;
}

function optionsWith(
  fetchImpl: typeof fetch,
  extra: Partial<AiDoctorReaderOptions> = {},
): AiDoctorReaderOptions {
  return {
    image: 'aW1hZ2Vt',
    mimeType: 'image/png',
    proxyUrl: 'https://proxy.example',
    timeoutMs: 500,
    fetchImpl,
    ...extra,
  };
}

test('prompt pede só o JSON do médico e proíbe invenção', () => {
  assert.match(AI_DOCTOR_PROMPT, /m[eé]dico emissor/);
  assert.match(AI_DOCTOR_PROMPT, /nunca o paciente/);
  assert.match(AI_DOCTOR_PROMPT, /"nome"/);
  assert.match(AI_DOCTOR_PROMPT, /"crm"/);
  assert.match(AI_DOCTOR_PROMPT, /"uf"/);
  assert.match(AI_DOCTOR_PROMPT, /Nao invente/);
});

test('lê o médico de uma resposta limpa', async () => {
  const doctor = await readDoctorWithAi(
    optionsWith(fetchReturning('{"nome": "Wesley Araújo Duarte", "crm": "12049", "uf": "MA"}')),
  );
  assert.deepEqual(doctor, { nome: 'Wesley Araújo Duarte', crm: '12049', uf: 'MA' });
});

test('tolera cerca de código e texto ao redor do JSON', async () => {
  const doctor = await readDoctorWithAi(
    optionsWith(
      fetchReturning('Claro! Aqui está:\n```json\n{"nome": "Dra. Ana Paula Souza", "crm": "987654", "uf": "SP"}\n```'),
    ),
  );
  assert.deepEqual(doctor, { nome: 'Dra. Ana Paula Souza', crm: '987654', uf: 'SP' });
});

test('muda o pedido para a imagem data URI correta', async () => {
  let capturedBody: unknown;
  const fetchImpl: typeof fetch = (...args) => {
    capturedBody = (args[1] as RequestInit).body;
    return fetchOk('{"nome": "João Silva", "crm": "123456", "uf": "SP"}') as unknown as Response;
  };
  await readDoctorWithAi(optionsWith(fetchImpl, { mimeType: 'image/jpeg' }));
  const body = JSON.parse(String(capturedBody));
  const imagePart = body.messages[0].content[1];
  assert.equal(imagePart.type, 'image_url');
  assert.match(imagePart.image_url.url, /^data:image\/jpeg;base64,/);
  assert.equal(body.model, 'z-ai/glm-5.3-flash');
  assert.equal(body.reasoning_effort, 'low');
});

test('campos implausíveis são descartados campo a campo', async () => {
  // Nome de uma palavra (implausível) e CRM de 9 dígitos: sobra só a UF.
  const doctor = await readDoctorWithAi(
    optionsWith(fetchReturning('{"nome": "WESLEY", "crm": "123456789", "uf": "ma"}')),
  );
  assert.deepEqual(doctor, { nome: '', crm: '', uf: 'MA' });
});

test('resposta sem nenhum campo válido vira null', async () => {
  const doctor = await readDoctorWithAi(
    optionsWith(fetchReturning('{"nome": "X", "crm": "12", "uf": "BRA"}')),
  );
  assert.equal(doctor, null);
});

test('resposta sem JSON utilizável vira null', async () => {
  assert.equal(
    await readDoctorWithAi(optionsWith(fetchReturning('Desculpe, não consegui ler.'))),
    null,
  );
});

test('content vazio (reasoning esgotado) vira null', async () => {
  assert.equal(await readDoctorWithAi(optionsWith(fetchReturning(''))), null);
  assert.equal(
    await readDoctorWithAi(optionsWith(fetchReturning({ choices: [] }))),
    null,
  );
});

test('erro HTTP do proxy vira null, nunca exceção', async () => {
  const fetchImpl: typeof fetch = () =>
    Promise.resolve({
      ok: false,
      status: 502,
      json: () => Promise.resolve({}),
    }) as unknown as ReturnType<typeof fetch>;
  assert.equal(await readDoctorWithAi(optionsWith(fetchImpl)), null);
});

test('falha de rede vira null, nunca exceção', async () => {
  const fetchImpl: typeof fetch = () => Promise.reject(new Error('boom'));
  assert.equal(await readDoctorWithAi(optionsWith(fetchImpl)), null);
});

test('timeout da chamada de IA vira null, nunca exceção', async () => {
  const fetchImpl: typeof fetch = ((_url, init) => {
    // Espelha o AbortSignal do leitor: rejeita quando o sinal aborta.
    return new Promise((_, reject) => {
      init?.signal?.addEventListener('abort', () =>
        reject(new Error('This operation was aborted')),
      );
    }) as unknown as Promise<Response>;
  }) as typeof fetch;
  assert.equal(
    await readDoctorWithAi(optionsWith(fetchImpl, { timeoutMs: 30 })),
    null,
  );
});

test('nome plausível de pessoa (mesmo paciente) passa — conferência é no app', async () => {
  // Nome de paciente completo é plausível demais para rejeitar por regex:
  // a conferência do usuário no formulário é a barreira final (regra do app).
  const doctor = await readDoctorWithAi(
    optionsWith(fetchReturning('{"nome": "Thiago Henrique Bezerra", "crm": "", "uf": ""}')),
  );
  assert.deepEqual(doctor, { nome: 'Thiago Henrique Bezerra', crm: '', uf: '' });
});
