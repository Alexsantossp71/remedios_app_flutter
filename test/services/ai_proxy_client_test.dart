import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:remedios_app_flutter/core/app_identity.dart';
import 'package:remedios_app_flutter/services/ai_proxy_client.dart';

/// Registra pedidos e responde conforme o cenário do teste.
class RecordingClient extends http.BaseClient {
  RecordingClient(this.handler);

  final Future<http.Response> Function(http.Request request) handler;

  final List<http.Request> requests = [];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest baseRequest) async {
    final request = baseRequest as http.Request;
    requests.add(request);
    final response = await handler(request);
    return http.StreamedResponse(
      Stream.value(utf8.encode(response.body)),
      response.statusCode,
      headers: response.headers,
    );
  }
}

http.Response _json(Object body, {int status = 200}) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json'},
);

http.Response _chatContent(String content, {int status = 200}) => _json({
  'choices': [
    {
      'message': {'content': content},
      'finish_reason': 'stop',
    },
  ],
}, status: status);

void main() {
  /// Dispara [call] contra um cliente que responde [body] com HTTP [status]
  /// e devolve a AiException capturada — usado nos grupos da API da Vercel.
  Future<AiException> captureVercelError(
    String body,
    int status,
    Future<void> Function(AiProxyClient proxy) call,
  ) async {
    final client = RecordingClient((request) async {
      return http.Response(body, status, headers: {'content-type': 'application/json'});
    });
    final proxy = AiProxyClient(client: client, isWebOverride: false);
    try {
      await call(proxy);
    } on AiException catch (error) {
      return error;
    }
    fail('deveria ter lançado AiException');
  }

  group('AiProxyClient — rotas do Worker', () {
    test('chat e catálogo usam os paths /v1/ reais do Worker', () async {
      // O Worker só aceita '/v1/chat/completions' (POST) e '/v1/models'
      // (GET); qualquer outro path cai no 404 genérico. Este teste fixa o
      // contrato ao vivo — sem o prefixo /v1 todas as chamadas falhariam.
      final client = RecordingClient((request) async {
        if (request.method == 'GET') return _json({'data': []});
        return _chatContent('ok');
      });
      final proxy = AiProxyClient(client: client, isWebOverride: false);
      await proxy.chatCompletion(
        messages: [
          {'role': 'user', 'content': 'olá'},
        ],
      );

      expect(client.requests, hasLength(2));
      final catalog = client.requests.firstWhere(
        (r) => r.method == 'GET' && r.url.path.endsWith('/models'),
      );
      expect(
        catalog.url.toString(),
        '${AiProxyClient.defaultProxyUrl}/v1/models',
      );
      final chat = client.requests.firstWhere((r) => r.method == 'POST');
      expect(
        chat.url.toString(),
        '${AiProxyClient.defaultProxyUrl}/v1/chat/completions',
      );
    });
  });

  group('AiProxyClient — cabeçalhos', () {
    test('nativo envia Origin autorizada e Content-Type JSON', () async {
      final client = RecordingClient((request) async => _chatContent('ok'));
      final proxy = AiProxyClient(client: client, isWebOverride: false);
      await proxy.chatCompletion(
        messages: [
          {'role': 'user', 'content': 'olá'},
        ],
      );

      expect(client.requests, isNotEmpty);
      final post = client.requests.firstWhere((r) => r.method == 'POST');
      expect(post.headers['Origin'], AiProxyClient.nativeOrigin);
      expect(post.headers['Content-Type'], 'application/json');
    });

    test('web não força Origin (o navegador decide)', () async {
      final client = RecordingClient((request) async => _chatContent('ok'));
      final proxy = AiProxyClient(client: client, isWebOverride: true);
      await proxy.chatCompletion(
        messages: [
          {'role': 'user', 'content': 'olá'},
        ],
      );

      final post = client.requests.firstWhere((r) => r.method == 'POST');
      expect(post.headers.containsKey('Origin'), isFalse);
    });

    test('web NÃO envia X-App-Token (preflight CORS do Worker rejeita)', () async {
      // Regressão 12/2026: com X-App-Token no pedido, o preflight do
      // Worker (allow-headers: Content-Type, Accept, Authorization)
      // reprovava e o navegador bloqueava TODAS as chamadas de IA —
      // interações e consultor de horários caíam no "Não foi possível
      // conectar". O Worker responde 200 sem o token (verificado ao
      // vivo), então no web ele não vai.
      final client = RecordingClient((request) async => _chatContent('ok'));
      final proxy = AiProxyClient(client: client, isWebOverride: true);
      await proxy.chatCompletion(
        messages: [
          {'role': 'user', 'content': 'olá'},
        ],
      );

      expect(client.requests, isNotEmpty);
      final post = client.requests.firstWhere((r) => r.method == 'POST');
      expect(post.headers.containsKey('x-app-token'), isFalse);
    });

    test('nativo mantém X-App-Token (não há preflight fora do navegador)', () async {
      final client = RecordingClient((request) async => _chatContent('ok'));
      final proxy = AiProxyClient(client: client, isWebOverride: false);
      await proxy.chatCompletion(
        messages: [
          {'role': 'user', 'content': 'olá'},
        ],
      );

      final post = client.requests.firstWhere((r) => r.method == 'POST');
      expect(post.headers['x-app-token'], appToken);
    });

    test('corpo do pedido é o formato OpenAI sem streaming', () async {
      final client = RecordingClient((request) async => _chatContent('ok'));
      final proxy = AiProxyClient(client: client, isWebOverride: false);
      await proxy.chatCompletion(
        messages: [
          {'role': 'user', 'content': 'olá'},
        ],
        maxTokens: 512,
        temperature: 0.3,
      );

      final body =
          jsonDecode(client.requests.last.body) as Map<String, dynamic>;
      expect(body['stream'], isFalse);
      expect(body['max_tokens'], 512);
      expect(body['temperature'], 0.3);
      expect(body['messages'], isA<List<dynamic>>());
    });

    test('extraBody entra no corpo do POST (reasoning_effort)', () async {
      // Regressão 12/2026: o glm passou a raciocinar antes do JSON e o
      // orçamento de tokens ia tudo embora; o serviço envia
      // reasoning_effort=low para conter o raciocínio.
      final client = RecordingClient((request) async => _chatContent('ok'));
      final proxy = AiProxyClient(client: client, isWebOverride: false);
      await proxy.chatCompletion(
        messages: [
          {'role': 'user', 'content': 'olá'},
        ],
        extraBody: const {'reasoning_effort': 'low'},
      );

      final body =
          jsonDecode(client.requests.last.body) as Map<String, dynamic>;
      expect(body['reasoning_effort'], 'low');
      // Os campos padrão continuam presentes junto do extra.
      expect(body['stream'], isFalse);
      expect(body['messages'], isA<List<dynamic>>());
    });
  });

  group('AiProxyClient — fallback de modelos', () {
    test('403 no primeiro modelo tenta o próximo e devolve conteúdo', () async {
      final usedModels = <String>[];
      final client = RecordingClient((request) async {
        if (request.url.path.endsWith('/models')) {
          return http.Response('', 404); // sem catálogo: usa lista estática
        }
        usedModels.add(jsonDecode(request.body)['model'] as String);
        if (usedModels.length == 1) {
          return http.Response(
            jsonEncode({
              'error': {'message': 'Modelo não permitido'},
            }),
            403,
          );
        }
        return _chatContent('resposta fina');
      });

      final proxy = AiProxyClient(client: client, isWebOverride: false);
      final content = await proxy.chatCompletion(
        messages: [
          {'role': 'user', 'content': 'olá'},
        ],
      );

      expect(content, 'resposta fina');
      expect(usedModels.first, AiProxyClient.textFallbacks.first);
      expect(usedModels[1], AiProxyClient.textFallbacks[1]);
    });

    test('catálogo /models filtra candidatos fora da conta', () async {
      final usedModels = <String>[];
      final client = RecordingClient((request) async {
        if (request.url.path.endsWith('/models')) {
          // Só este modelo existe na conta; z-ai/glm-5.3-flash não.
          return _json({
            'data': [
              {'id': 'stepfun-ai/step-5-preview'},
            ],
          });
        }
        usedModels.add(jsonDecode(request.body)['model'] as String);
        return _chatContent('feito');
      });

      final proxy = AiProxyClient(client: client, isWebOverride: false);
      final content = await proxy.chatCompletion(
        messages: [
          {'role': 'user', 'content': 'olá'},
        ],
      );

      expect(content, 'feito');
      expect(usedModels, ['stepfun-ai/step-5-preview']);
    });

    test('429 do limite do proxy NÃO troca de modelo', () async {
      var chatRequests = 0;
      final client = RecordingClient((request) async {
        if (request.url.path.endsWith('/models')) {
          return http.Response('', 404);
        }
        chatRequests++;
        return http.Response(
          jsonEncode({
            'error': {
              'message':
                  'Limite de uso do proxy atingido. Tente novamente em ~30s.',
            },
          }),
          429,
        );
      });

      final proxy = AiProxyClient(client: client, isWebOverride: false);

      await expectLater(
        proxy.chatCompletion(
          messages: [
            {'role': 'user', 'content': 'olá'},
          ],
        ),
        throwsA(isA<AiException>()),
      );
      expect(chatRequests, 1);
    });

    test('resposta vazia lança mensagem amigável', () async {
      final client = RecordingClient((request) async => _chatContent('   '));
      final proxy = AiProxyClient(client: client, isWebOverride: false);

      await expectLater(
        proxy.chatCompletion(
          messages: [
            {'role': 'user', 'content': 'olá'},
          ],
        ),
        throwsA(
          isA<AiException>().having(
            (e) => e.message,
            'message',
            contains('sem conteúdo válido'),
          ),
        ),
      );
    });
  });

  group('AiProxyClient — extração de conteúdo', () {
    test('extractChatContent aceita string e lista de partes', () {
      expect(AiProxyClient.extractChatContent('texto'), 'texto');
      expect(
        AiProxyClient.extractChatContent([
          {'type': 'text', 'text': 'par'},
          {
            'type': 'image_url',
            'image_url': {'url': 'x'},
          },
          {'type': 'text', 'text': 'te'},
        ]),
        'parte',
      );
      expect(AiProxyClient.extractChatContent(null), '');
    });

    test('timeout padrão cobre modelos de raciocínio (>= 30 s)', () {
      // Regressão: com 12 s, os modelos de raciocínio gratuitos da NVIDIA
      // (15-35 s) eram cortados no meio e a chamada caía no fallback.
      expect(
        AiProxyClient.defaultRequestTimeout,
        greaterThanOrEqualTo(const Duration(seconds: 30)),
      );
    });

    test('readServiceError lê error.message do proxy e do upstream', () {
      expect(
        AiProxyClient.readServiceError(
          jsonEncode({
            'error': {'message': 'boom'},
          }),
        ),
        'boom',
      );
      expect(AiProxyClient.readServiceError('não é json'), '');
    });

    test('describeHttpError traduz os status principais', () {
      expect(
        AiProxyClient.describeHttpError(401, ''),
        contains('autenticação'),
      );
      expect(AiProxyClient.describeHttpError(413, ''), contains('grande'));
      expect(
        AiProxyClient.describeHttpError(500, ''),
        contains('indisponível'),
      );
      expect(AiProxyClient.describeHttpError(418, ''), contains('HTTP 418'));
      expect(
        AiProxyClient.describeHttpError(
          429,
          jsonEncode({
            'error': {'message': 'Detalhe do upstream'},
          }),
        ),
        'Detalhe do upstream',
      );
      // Corpo não-JSON volta à mensagem padrão (port fiel do React).
      expect(
        AiProxyClient.describeHttpError(429, 'Detalhe do upstream'),
        contains('limite de solicitações'),
      );
    });
  });

  group('AiProxyClient — checagem de interações (API Vercel)', () {
    Future<AiException> capture502(String body) => captureVercelError(
          body,
          502,
          (proxy) => proxy.interactionsCompletion([
            {'name': 'A', 'dosage': '1mg'},
            {'name': 'B', 'dosage': '2mg'},
          ]),
        );

    test('502 lista os provedores reportados pelo backend (com Groq)', () async {
      // Regressão 12/2026: a cadeia do backend ganhou Groq como 3º provedor;
      // a mensagem deve refletir dinamicamente o que o servidor reportar.
      final error = await capture502(
        jsonEncode({
          'error': 'ai_providers_unavailable',
          'providers': {
            'pollinations': 'http_400:model_not_found',
            'nvidia': 'timeout:AbortError',
            'groq': 'http_503:down',
          },
        }),
      );
      expect(error.status, 502);
      expect(error.message, contains('Pollinations: http_400:model_not_found'));
      expect(error.message, contains('NVIDIA: timeout:AbortError'));
      expect(error.message, contains('Groq: http_503:down'));
    });

    test('502 com provedor desconhecido usa o id bruto sem quebrar', () async {
      final error = await capture502(
        jsonEncode({
          'error': 'ai_providers_unavailable',
          'providers': {'futuro-provedor': 'http_500'},
        }),
      );
      expect(error.message, contains('futuro-provedor: http_500'));
    });

    test('502 sem mapa de provedores cai na mensagem genérica', () async {
      final error = await capture502(
        jsonEncode({'error': 'ai_providers_unavailable'}),
      );
      expect(error.message, 'Os provedores de IA estão temporariamente indisponíveis.');
    });

    test('envia medications e X-App-Token para a API da Vercel', () async {
      final client = RecordingClient((request) async {
        return http.Response(
          jsonEncode({'content': '{"summary":"ok"}', 'provider': 'pollinations'}),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      final proxy = AiProxyClient(client: client, isWebOverride: false);
      final content = await proxy.interactionsCompletion([
        {'name': 'Amoxicilina', 'dosage': '500mg'},
        {'name': 'Losartana', 'dosage': '50mg'},
      ]);
      expect(content, '{"summary":"ok"}');
      final request = client.requests.single;
      expect(
        request.url.toString(),
        'https://remedios-app-flutter.vercel.app/api/ai-interactions',
      );
      expect(request.headers['x-app-token'], appToken);
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      expect(body['medications'], hasLength(2));
    });
  });

  group('AiProxyClient — consultor de horários (API Vercel)', () {
    List<Map<String, dynamic>> meds() => [
      {
        'id': 't1',
        'name': 'Losartana',
        'dosage': '50mg',
        'instructions': '',
        'times': ['08:00'],
        'frequencyDays': 1,
        'continuous': true,
      },
    ];

    test('envia medications e X-App-Token para /api/ai-schedule', () async {
      final client = RecordingClient((request) async {
        return http.Response(
          jsonEncode({
            'content': '{"summary":"ok","suggestions":[]}',
            'provider': 'nvidia',
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      final proxy = AiProxyClient(client: client, isWebOverride: false);
      final content = await proxy.scheduleCompletion(meds());
      expect(content, '{"summary":"ok","suggestions":[]}');
      final request = client.requests.single;
      expect(
        request.url.toString(),
        'https://remedios-app-flutter.vercel.app/api/ai-schedule',
      );
      expect(request.headers['x-app-token'], appToken);
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      expect(body['medications'], hasLength(1));
      expect((body['medications'] as List).first, isA<Map>());
    });

    test('502 lista os provedores reportados (mesma mensagem das interações)', () async {
      final error = await captureVercelError(
        jsonEncode({
          'error': 'ai_providers_unavailable',
          'providers': {
            'pollinations': 'http_400:model_not_found',
            'nvidia': 'timeout:AbortError',
            'groq': 'http_503:down',
          },
        }),
        502,
        (proxy) => proxy.scheduleCompletion(meds()),
      );
      expect(error.status, 502);
      expect(error.message, contains('Pollinations: http_400:model_not_found'));
      expect(error.message, contains('NVIDIA: timeout:AbortError'));
      expect(error.message, contains('Groq: http_503:down'));
    });

    test('429 e 503 usam as mensagens amigáveis do contrato', () async {
      final rateLimited = await captureVercelError(
        jsonEncode({'error': 'rate_limited'}),
        429,
        (proxy) => proxy.scheduleCompletion(meds()),
      );
      expect(rateLimited.message, contains('Limite de análises'));

      final notConfigured = await captureVercelError(
        jsonEncode({'error': 'ai_provider_not_configured'}),
        503,
        (proxy) => proxy.scheduleCompletion(meds()),
      );
      expect(notConfigured.message, contains('ainda não está configurado'));
    });

    test('200 sem content devolve mensagem de resposta inválida', () async {
      final error = await captureVercelError(
        jsonEncode({'provider': 'nvidia'}),
        200,
        (proxy) => proxy.scheduleCompletion(meds()),
      );
      expect(error.message, contains('resposta inválida'));
    });
  });
}
