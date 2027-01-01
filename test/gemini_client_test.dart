import 'dart:convert';
import 'dart:typed_data';

import 'package:cheflab/core/services/gemini_client.dart';
import 'package:cheflab/features/importer/data/gemini_vision_service.dart';
import 'package:cheflab/features/importer/data/recipe_import_service.dart';
import 'package:cheflab/features/meal_planner/data/smart_meal_planner_service.dart';
import 'package:cheflab/features/recipe_detail/data/cooking_assistant_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) => handler(options);

  @override
  void close({bool force = false}) {}
}

void main() {
  group('GeminiClient (unified BYOK client)', () {
    test('uses single defaultModel constant (gemini-3.5-flash-lite) across all 3 services', () {
      expect(GeminiClient.defaultModel, 'gemini-3.5-flash-lite');

      final expectedUrl =
          'https://generativelanguage.googleapis.com/v1beta/models/${GeminiClient.defaultModel}:generateContent';

      expect(GeminiClient().endpointUrl, expectedUrl);
      expect(CookingAssistantService().endpointUrl, expectedUrl);
      expect(SmartMealPlannerService().endpointUrl, expectedUrl);
      expect(GeminiVisionService().endpointUrl, expectedUrl);
    });

    test('retries transient 429 and 503 responses with backoff before succeeding', () async {
      var attempts = 0;
      final recordedDelays = <Duration>[];

      final dio = Dio()
        ..httpClientAdapter = _StubAdapter((options) async {
          attempts++;
          if (attempts == 1) {
            return ResponseBody.fromString(
              jsonEncode({'error': {'message': 'Rate limit exceeded'}}),
              429,
              headers: {
                Headers.contentTypeHeader: [Headers.jsonContentType],
              },
            );
          }
          if (attempts == 2) {
            return ResponseBody.fromString(
              jsonEncode({'error': {'message': 'Service temporarily overloaded'}}),
              503,
              headers: {
                Headers.contentTypeHeader: [Headers.jsonContentType],
              },
            );
          }
          return ResponseBody.fromString(
            jsonEncode({
              'candidates': [
                {
                  'content': {
                    'parts': [
                      {'text': 'Respuesta exitosa tras reintentos.'},
                    ],
                  },
                },
              ],
            }),
            200,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
        });

      final client = GeminiClient(
        dio: dio,
        maxRetries: 2,
        retryDelays: const [
          Duration(milliseconds: 100),
          Duration(milliseconds: 200),
        ],
        delayFn: (delay) async => recordedDelays.add(delay),
      );

      final text = await client.generateText(
        apiKey: 'AIzaSyRetryTestKey',
        parts: const [
          {'text': 'Hola'},
        ],
      );

      expect(attempts, 3);
      expect(recordedDelays, const [
        Duration(milliseconds: 100),
        Duration(milliseconds: 200),
      ]);
      expect(text, 'Respuesta exitosa tras reintentos.');
    });

    test('does not retry non-transient 401/403 authentication errors', () async {
      var attempts = 0;
      final dio = Dio()
        ..httpClientAdapter = _StubAdapter((options) async {
          attempts++;
          return ResponseBody.fromString(
            jsonEncode({'error': {'message': 'API key not valid'}}),
            403,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
        });

      final client = GeminiClient(
        dio: dio,
        maxRetries: 2,
        delayFn: (_) async {},
      );

      await expectLater(
        () => client.generateText(
          apiKey: 'bad-key',
          parts: const [
            {'text': 'Hola'},
          ],
        ),
        throwsA(
          isA<RecipeImportException>()
              .having((e) => e.isAuthError, 'isAuthError', true)
              .having(
                (e) => e.kind,
                'kind',
                RecipeImportErrorKind.invalidApiKey,
              ),
        ),
      );
      expect(attempts, 1);
    });

    test('fails fast when API key is missing and maps exhausted 429 cleanly', () async {
      var attempts = 0;
      final dio = Dio()
        ..httpClientAdapter = _StubAdapter((options) async {
          attempts++;
          return ResponseBody.fromString(
            jsonEncode({'error': {'message': 'Quota exceeded'}}),
            429,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
        });

      final client = GeminiClient(
        dio: dio,
        maxRetries: 1,
        delayFn: (_) async {},
      );

      await expectLater(
        () => client.generateContent(
          apiKey: '   ',
          parts: const [
            {'text': 'Hola'},
          ],
        ),
        throwsA(
          isA<RecipeImportException>().having(
            (e) => e.kind,
            'kind',
            RecipeImportErrorKind.missingApiKey,
          ),
        ),
      );
      expect(attempts, 0);

      await expectLater(
        () => client.generateContent(
          apiKey: 'AIzaSyQuotaTest',
          parts: const [
            {'text': 'Hola'},
          ],
        ),
        throwsA(
          isA<RecipeImportException>()
              .having((e) => e.statusCode, 'statusCode', 429)
              .having(
                (e) => e.kind,
                'kind',
                RecipeImportErrorKind.rateLimited,
              ),
        ),
      );
      expect(attempts, 2);
    });
  });
}
