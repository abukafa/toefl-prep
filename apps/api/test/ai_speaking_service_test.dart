import 'dart:convert';

import 'package:api/services/ai_speaking_service.dart';
import 'package:dotenv/dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

void main() {
  group('AiSpeakingConfig', () {
    test('loads keys and comma-separated models from DotEnv', () {
      final env = DotEnv(includePlatformEnvironment: false, quiet: true)
        ..addAll(<String, String>{
          'GEMINI_API_KEY': 'gem-key',
          'GEMINI_MODELS': 'gemini-2.5-flash, gemini-2.0-flash',
          'OPENAI_API_KEY': 'oa-key',
          'OPENAI_MODELS': 'gpt-4o-mini,gpt-4.1-mini',
          'GROQ_API_KEY': 'gq-key',
          'GROQ_MODELS': 'llama-3.3-70b-versatile',
        });

      final config = AiSpeakingConfig.fromEnvironment(env);
      expect(config.geminiApiKey, 'gem-key');
      expect(config.geminiModels, <String>[
        'gemini-2.5-flash',
        'gemini-2.0-flash',
      ]);
      expect(config.openaiApiKey, 'oa-key');
      expect(config.openaiModels, <String>['gpt-4o-mini', 'gpt-4.1-mini']);
      expect(config.groqApiKey, 'gq-key');
      expect(config.groqModels, <String>['llama-3.3-70b-versatile']);
    });
  });

  group('AiSpeakingService', () {
    test(
      'falls back from 429 rate-limited model 1 to model 2 and returns modelUsed',
      () async {
        final calledUrls = <String>[];
        var sawInlineAudio = false;

        final mockClient = MockClient((http.Request request) async {
          calledUrls.add(request.url.toString());

          if (request.url.path.contains('gemini-2.5-flash')) {
            return http.Response(
              jsonEncode(<String, dynamic>{
                'error': <String, dynamic>{
                  'code': 429,
                  'message': 'Quota exceeded',
                },
              }),
              429,
            );
          }

          if (request.url.path.contains('gemini-2.0-flash')) {
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            final contents = body['contents'] as List<dynamic>;
            final parts =
                (contents.first as Map<String, dynamic>)['parts'] as List<dynamic>;
            sawInlineAudio = parts.any(
              (p) => p is Map<String, dynamic> && p.containsKey('inlineData'),
            );

            return http.Response(
              jsonEncode(<String, dynamic>{
                'candidates': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'content': <String, dynamic>{
                      'parts': <Map<String, dynamic>>[
                        <String, dynamic>{
                          'text': jsonEncode(<String, dynamic>{
                            'transcript':
                                'I strongly prefer studying in a quiet library because it helps me focus.',
                            'bandScore': 5.0,
                            'pronunciation': 88,
                            'coherence': 5.0,
                            'lexicalResource': 'High',
                            'fillerCount': 1,
                            'feedback':
                                'Well-organized response with strong supporting reasons.',
                          }),
                        },
                      ],
                    },
                  },
                ],
              }),
              200,
              headers: const <String, String>{
                'content-type': 'application/json',
              },
            );
          }

          return http.Response('Unexpected URL', 500);
        });

        final service = AiSpeakingService(
          config: const AiSpeakingConfig(
            geminiApiKey: 'test-gemini-key',
            geminiModels: <String>[
              'gemini-2.5-flash',
              'gemini-2.0-flash',
              'gemini-1.5-flash',
            ],
          ),
          httpClient: mockClient,
        );

        final result = await service.evaluateSpeaking(
          prompt: 'Do you prefer studying alone or in a group?',
          audioStorageKey: 'speaking/2026/12/test_01.m4a',
          durationSec: 45,
          audioBytes: <int>[1, 2, 3, 4, 5],
          mimeType: 'audio/mp4',
        );

        expect(calledUrls.length, 2);
        expect(calledUrls[0], contains('gemini-2.5-flash'));
        expect(calledUrls[1], contains('gemini-2.0-flash'));
        expect(sawInlineAudio, isTrue);

        expect(result.modelUsed, 'gemini-2.0-flash');
        expect(result.bandScore, 5.0);
        expect(result.pronunciation, 88);
        expect(result.coherence, 5.0);
        expect(result.lexicalResource, 'High');
        expect(result.fillerCount, 1);
        expect(
          result.transcript,
          'I strongly prefer studying in a quiet library because it helps me focus.',
        );
        expect(
          result.feedback,
          'Well-organized response with strong supporting reasons.',
        );
      },
    );

    test(
      'falls back cleanly to local-stub with valid 1.0-6.0 score when all models return 429',
      () async {
        var callCount = 0;
        final mockClient = MockClient((http.Request request) async {
          callCount++;
          return http.Response('{"error": "rate_limit"}', 429);
        });

        final service = AiSpeakingService(
          config: const AiSpeakingConfig(
            geminiApiKey: 'test-gemini-key',
            geminiModels: <String>[
              'gemini-2.5-flash',
              'gemini-2.0-flash',
            ],
            openaiApiKey: 'test-openai-key',
            openaiModels: <String>['gpt-4o-mini'],
            groqApiKey: 'test-groq-key',
            groqModels: <String>['llama-3.3-70b-versatile'],
          ),
          httpClient: mockClient,
        );

        final result = await service.evaluateSpeaking(
          prompt: 'Describe a memorable academic project.',
          audioStorageKey: 'speaking/2026/12/test_fallback.m4a',
          durationSec: 40,
        );

        expect(callCount, 4); // 2 gemini + 1 openai + 1 groq
        expect(result.modelUsed, 'local-stub');
        expect(result.bandScore, inInclusiveRange(1.0, 6.0));
        expect(result.coherence, inInclusiveRange(1.0, 6.0));
        expect(result.pronunciation, inInclusiveRange(0, 100));
        expect(result.lexicalResource, isIn(<String>['Low', 'Medium', 'High']));
        expect(result.fillerCount, greaterThanOrEqualTo(0));
        expect(result.transcript, isNotEmpty);
        expect(result.feedback, isNotEmpty);
      },
    );

    test(
      'falls back to OpenAI Whisper + Chat Completions when Gemini fails',
      () async {
        final mockClient = MockClient((http.Request request) async {
          final host = request.url.host;
          if (host.contains('googleapis.com')) {
            return http.Response('Service unavailable', 503);
          }
          if (host.contains('api.openai.com') &&
              request.url.path.endsWith('/audio/transcriptions')) {
            return http.Response(
              jsonEncode(<String, dynamic>{
                'text': 'In the lecture, the professor discusses urban heat islands.',
              }),
              200,
            );
          }
          if (host.contains('api.openai.com') &&
              request.url.path.endsWith('/chat/completions')) {
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            if (body['model'] == 'gpt-4o-mini') {
              return http.Response('Rate limited', 429);
            }
            return http.Response(
              jsonEncode(<String, dynamic>{
                'choices': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'message': <String, dynamic>{
                      'content': jsonEncode(<String, dynamic>{
                        'transcript':
                            'In the lecture, the professor discusses urban heat islands.',
                        'bandScore': 4.5,
                        'pronunciation': 84,
                        'coherence': 4.5,
                        'lexicalResource': 'Medium',
                        'fillerCount': 2,
                        'feedback': 'Good summary of the lecture points.',
                      }),
                    },
                  },
                ],
              }),
              200,
            );
          }
          return http.Response('Not found', 404);
        });

        final service = AiSpeakingService(
          config: const AiSpeakingConfig(
            geminiApiKey: 'gem-key',
            geminiModels: <String>['gemini-2.5-flash'],
            openaiApiKey: 'oa-key',
            openaiModels: <String>['gpt-4o-mini', 'gpt-4.1-mini'],
          ),
          httpClient: mockClient,
        );

        final result = await service.evaluateSpeaking(
          prompt: 'Summarize the lecture on urban heat islands.',
          audioStorageKey: 'speaking/2026/12/test_oa.wav',
          durationSec: 60,
          audioBytes: <int>[10, 20, 30],
          mimeType: 'audio/wav',
        );

        expect(result.modelUsed, 'gpt-4.1-mini');
        expect(result.bandScore, 4.5);
        expect(
          result.transcript,
          'In the lecture, the professor discusses urban heat islands.',
        );
      },
    );
  });
}
