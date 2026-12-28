import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:dotenv/dotenv.dart';
import 'package:http/http.dart' as http;

/// Configuration for multi-provider AI Speaking evaluation (Gemini, OpenAI, Groq).
class AiSpeakingConfig {
  const AiSpeakingConfig({
    this.geminiApiKey = '',
    this.geminiModels = defaultGeminiModels,
    this.openaiApiKey = '',
    this.openaiModels = defaultOpenaiModels,
    this.groqApiKey = '',
    this.groqModels = defaultGroqModels,
  });

  static const List<String> defaultGeminiModels = <String>[
    'gemini-2.5-flash',
    'gemini-2.0-flash',
    'gemini-1.5-flash',
  ];

  static const List<String> defaultOpenaiModels = <String>[
    'gpt-4o-mini',
    'gpt-4.1-mini',
  ];

  static const List<String> defaultGroqModels = <String>[
    'llama-3.3-70b-versatile',
  ];

  final String geminiApiKey;
  final List<String> geminiModels;
  final String openaiApiKey;
  final List<String> openaiModels;
  final String groqApiKey;
  final List<String> groqModels;

  /// Loads API keys and model fallback lists from [DotEnv] and/or [Platform.environment].
  factory AiSpeakingConfig.fromEnvironment([DotEnv? env]) {
    String read(String key) {
      final fromDotEnv = env?[key];
      if (fromDotEnv != null && fromDotEnv.trim().isNotEmpty) {
        return fromDotEnv.trim();
      }
      return (Platform.environment[key] ?? '').trim();
    }

    List<String> parseModels(String key, List<String> fallback) {
      final raw = read(key);
      if (raw.isEmpty) return fallback;
      final parsed = raw
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList(growable: false);
      return parsed.isEmpty ? fallback : parsed;
    }

    return AiSpeakingConfig(
      geminiApiKey: read('GEMINI_API_KEY'),
      geminiModels: parseModels('GEMINI_MODELS', defaultGeminiModels),
      openaiApiKey: read('OPENAI_API_KEY'),
      openaiModels: parseModels('OPENAI_MODELS', defaultOpenaiModels),
      groqApiKey: read('GROQ_API_KEY'),
      groqModels: parseModels('GROQ_MODELS', defaultGroqModels),
    );
  }
}

/// Structured TOEFL Speaking evaluation result returned by [AiSpeakingService].
class AiSpeakingResult {
  const AiSpeakingResult({
    required this.transcript,
    required this.bandScore,
    required this.pronunciation,
    required this.coherence,
    required this.lexicalResource,
    required this.fillerCount,
    required this.feedback,
    required this.modelUsed,
  });

  final String transcript;
  final double bandScore;
  final int pronunciation;
  final double coherence;
  final String lexicalResource;
  final int fillerCount;
  final String feedback;
  final String modelUsed;

  Map<String, dynamic> toAiEvaluationMap() {
    return <String, dynamic>{
      'bandScore': bandScore,
      'pronunciation': pronunciation,
      'coherence': coherence,
      'lexicalResource': lexicalResource,
      'fillerCount': fillerCount,
      'feedback': feedback,
      'modelUsed': modelUsed,
    };
  }
}

/// Structured TOEFL Writing evaluation result returned by [AiSpeakingService].
class AiWritingResult {
  const AiWritingResult({
    required this.bandScore,
    required this.coherence,
    required this.lexicalResource,
    required this.feedback,
    required this.modelUsed,
  });

  final double bandScore;
  final double coherence;
  final String lexicalResource;
  final String feedback;
  final String modelUsed;

  Map<String, dynamic> toAiEvaluationMap() {
    return <String, dynamic>{
      'bandScore': bandScore,
      'coherence': coherence,
      'lexicalResource': lexicalResource,
      'feedback': feedback,
      'modelUsed': modelUsed,
    };
  }
}

/// Evaluates TOEFL iBT Speaking & Writing responses using multi-provider,
/// multi-model fallback (Gemini -> OpenAI -> Groq -> local deterministic stub).
class AiSpeakingService {
  AiSpeakingService({
    required this.config,
    http.Client? httpClient,
  }) : _httpClient = httpClient ?? http.Client();

  final AiSpeakingConfig config;
  final http.Client _httpClient;

  static const Duration _requestTimeout = Duration(seconds: 45);

  /// Evaluates speaking audio and returns structured TOEFL Band 1.0–6.0 scoring.
  ///
  /// Never throws on provider/rate-limit failures; falls back cleanly to
  /// `local-stub` if all configured providers fail or are unavailable.
  Future<AiSpeakingResult> evaluateSpeaking({
    required String prompt,
    required String audioStorageKey,
    required int durationSec,
    List<int>? audioBytes,
    String mimeType = 'audio/mp4',
  }) async {
    final aiResult = await _evaluateWithChain<AiSpeakingResult>(
      tryGeminiModel: (model) async {
        final parts = <Map<String, dynamic>>[
          <String, dynamic>{
            'text': _buildEvaluationPrompt(
              prompt: prompt,
              durationSec: durationSec,
            ),
          },
        ];
        if (audioBytes != null && audioBytes.isNotEmpty) {
          parts.add(<String, dynamic>{
            'inlineData': <String, dynamic>{
              'mimeType': mimeType,
              'data': base64Encode(audioBytes),
            },
          });
        }
        final rawText = await _postGeminiParts(model: model, parts: parts);
        if (rawText == null) return null;
        return _parseEvaluationJson(rawText, modelUsed: model);
      },
      tryOpenAiCompatible: ({
        required String apiKey,
        required List<String> models,
        required Uri whisperUrl,
        required String whisperModel,
        required Uri chatUrl,
      }) async {
        String? transcript;
        if (audioBytes != null && audioBytes.isNotEmpty) {
          transcript = await _transcribeWhisper(
            uri: whisperUrl,
            apiKey: apiKey,
            model: whisperModel,
            audioBytes: audioBytes,
            mimeType: mimeType,
          );
          if (transcript == null) return null;
        }

        final userContent = transcript != null
            ? '${_buildEvaluationPrompt(prompt: prompt, durationSec: durationSec)}\n\n'
                'Speaker Transcript:\n"$transcript"'
            : _buildEvaluationPrompt(prompt: prompt, durationSec: durationSec);

        for (final model in models) {
          final rawText = await _postOpenAiChat(
            apiKey: apiKey,
            chatUrl: chatUrl,
            model: model,
            systemPrompt:
                'You are an official TOEFL iBT Speaking examiner. Return strictly valid JSON.',
            userContent: userContent,
          );
          if (rawText == null) continue;
          final parsed = _parseEvaluationJson(
            rawText,
            modelUsed: model,
            fallbackTranscript: transcript,
          );
          if (parsed != null) return parsed;
        }
        return null;
      },
    );

    if (aiResult != null) return aiResult;

    // Clean local fallback so the API never crashes when offline or rate-limited.
    return _evaluateLocalStub(
      audioStorageKey: audioStorageKey,
      durationSec: durationSec,
    );
  }

  /// Evaluates free-text TOEFL Writing responses on the TOEFL Band 1.0–6.0 scale.
  ///
  /// Uses the same Gemini -> OpenAI -> Groq multi-model fallback chain and
  /// falls back cleanly to a deterministic local rubric when offline or 429.
  Future<AiWritingResult> evaluateWriting({
    required String prompt,
    required String responseText,
    String? rubricHint,
  }) async {
    final writingPrompt = _buildWritingEvaluationPrompt(
      prompt: prompt,
      responseText: responseText,
      rubricHint: rubricHint,
    );

    final aiResult = await _evaluateWithChain<AiWritingResult>(
      tryGeminiModel: (model) async {
        final rawText = await _postGeminiParts(
          model: model,
          parts: <Map<String, dynamic>>[
            <String, dynamic>{'text': writingPrompt},
          ],
        );
        if (rawText == null) return null;
        return _parseWritingJson(rawText, modelUsed: model);
      },
      tryOpenAiCompatible: ({
        required String apiKey,
        required List<String> models,
        required Uri whisperUrl,
        required String whisperModel,
        required Uri chatUrl,
      }) async {
        for (final model in models) {
          final rawText = await _postOpenAiChat(
            apiKey: apiKey,
            chatUrl: chatUrl,
            model: model,
            systemPrompt:
                'You are an official TOEFL iBT Writing examiner. Return strictly valid JSON.',
            userContent: writingPrompt,
          );
          if (rawText == null) continue;
          final parsed = _parseWritingJson(rawText, modelUsed: model);
          if (parsed != null) return parsed;
        }
        return null;
      },
    );

    if (aiResult != null) return aiResult;

    return _evaluateWritingLocalFallback(
      responseText: responseText,
      rubricHint: rubricHint,
    );
  }

  Future<T?> _evaluateWithChain<T>({
    required Future<T?> Function(String model) tryGeminiModel,
    required Future<T?> Function({
      required String apiKey,
      required List<String> models,
      required Uri whisperUrl,
      required String whisperModel,
      required Uri chatUrl,
    }) tryOpenAiCompatible,
  }) async {
    // 1. Try Gemini models in order.
    if (config.geminiApiKey.isNotEmpty) {
      for (final model in config.geminiModels) {
        final result = await tryGeminiModel(model);
        if (result != null) return result;
      }
    }

    // 2. Try OpenAI models.
    if (config.openaiApiKey.isNotEmpty) {
      final result = await tryOpenAiCompatible(
        apiKey: config.openaiApiKey,
        models: config.openaiModels,
        whisperUrl: Uri.parse('https://api.openai.com/v1/audio/transcriptions'),
        whisperModel: 'whisper-1',
        chatUrl: Uri.parse('https://api.openai.com/v1/chat/completions'),
      );
      if (result != null) return result;
    }

    // 3. Try Groq models.
    if (config.groqApiKey.isNotEmpty) {
      final result = await tryOpenAiCompatible(
        apiKey: config.groqApiKey,
        models: config.groqModels,
        whisperUrl:
            Uri.parse('https://api.groq.com/openai/v1/audio/transcriptions'),
        whisperModel: 'whisper-large-v3-turbo',
        chatUrl: Uri.parse('https://api.groq.com/openai/v1/chat/completions'),
      );
      if (result != null) return result;
    }

    return null;
  }

  Future<String?> _postGeminiParts({
    required String model,
    required List<Map<String, dynamic>> parts,
  }) async {
    final uri = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent'
      '?key=${Uri.encodeQueryComponent(config.geminiApiKey)}',
    );

    final payload = <String, dynamic>{
      'contents': <Map<String, dynamic>>[
        <String, dynamic>{'parts': parts},
      ],
      'generationConfig': <String, dynamic>{
        'responseMimeType': 'application/json',
        'temperature': 0.2,
      },
    };

    try {
      final response = await _httpClient
          .post(
            uri,
            headers: const <String, String>{
              'content-type': 'application/json',
            },
            body: jsonEncode(payload),
          )
          .timeout(_requestTimeout);

      if (_shouldFallbackStatus(response.statusCode)) {
        return null;
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) return null;

      final candidates = decoded['candidates'];
      if (candidates is! List || candidates.isEmpty) return null;

      final firstCandidate = candidates.first;
      if (firstCandidate is! Map<String, dynamic>) return null;

      final content = firstCandidate['content'];
      if (content is! Map<String, dynamic>) return null;

      final resParts = content['parts'];
      if (resParts is! List || resParts.isEmpty) return null;

      final text = (resParts.first as Map?)?['text'];
      if (text is! String || text.trim().isEmpty) return null;

      return text;
    } catch (_) {
      return null;
    }
  }

  Future<String?> _postOpenAiChat({
    required String apiKey,
    required Uri chatUrl,
    required String model,
    required String systemPrompt,
    required String userContent,
  }) async {
    final payload = <String, dynamic>{
      'model': model,
      'temperature': 0.2,
      'response_format': const <String, String>{'type': 'json_object'},
      'messages': <Map<String, String>>[
        <String, String>{
          'role': 'system',
          'content': systemPrompt,
        },
        <String, String>{
          'role': 'user',
          'content': userContent,
        },
      ],
    };

    try {
      final response = await _httpClient
          .post(
            chatUrl,
            headers: <String, String>{
              'content-type': 'application/json',
              'authorization': 'Bearer $apiKey',
            },
            body: jsonEncode(payload),
          )
          .timeout(_requestTimeout);

      if (_shouldFallbackStatus(response.statusCode)) {
        return null;
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) return null;

      final choices = decoded['choices'];
      if (choices is! List || choices.isEmpty) return null;

      final message = (choices.first as Map?)?['message'];
      final content = (message as Map?)?['content'];
      if (content is! String || content.trim().isEmpty) return null;

      return content;
    } catch (_) {
      return null;
    }
  }

  Future<String?> _transcribeWhisper({
    required Uri uri,
    required String apiKey,
    required String model,
    required List<int> audioBytes,
    required String mimeType,
  }) async {
    try {
      final ext = _extensionFromMimeType(mimeType);
      final req = http.MultipartRequest('POST', uri)
        ..headers['authorization'] = 'Bearer $apiKey'
        ..fields['model'] = model
        ..files.add(
          http.MultipartFile.fromBytes(
            'file',
            audioBytes,
            filename: 'speaking.$ext',
          ),
        );

      final streamed = await _httpClient.send(req).timeout(_requestTimeout);
      if (_shouldFallbackStatus(streamed.statusCode)) {
        return null;
      }

      final body = await streamed.stream.bytesToString();
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        final text = decoded['text'];
        if (text is String && text.trim().isNotEmpty) {
          return text.trim();
        }
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  bool _shouldFallbackStatus(int statusCode) {
    return statusCode == 429 ||
        statusCode == 503 ||
        statusCode == 500 ||
        statusCode < 200 ||
        statusCode >= 300;
  }

  String _buildEvaluationPrompt({
    required String prompt,
    required int durationSec,
  }) {
    final safePrompt = prompt.trim().isEmpty
        ? 'Respond to the TOEFL Speaking prompt clearly with supporting details.'
        : prompt.trim();
    return '''
Evaluate this TOEFL iBT Speaking response on the TOEFL Band 1.0–6.0 scale.
Task Prompt: "$safePrompt"
Recording Duration: $durationSec seconds.

Return ONLY a valid JSON object with these exact keys:
{
  "transcript": "verbatim or reconstructed transcript of the response",
  "bandScore": 4.5,
  "pronunciation": 82,
  "coherence": 4.5,
  "lexicalResource": "Medium",
  "fillerCount": 2,
  "feedback": "Concise, actionable feedback on delivery, language use, and topic development."
}

Constraints:
- bandScore: number between 1.0 and 6.0 (in 0.5 increments preferred)
- pronunciation: integer between 0 and 100
- coherence: number between 1.0 and 6.0
- lexicalResource: exactly one of "Low", "Medium", "High"
- fillerCount: non-negative integer
''';
  }

  AiSpeakingResult? _parseEvaluationJson(
    String rawText, {
    required String modelUsed,
    String? fallbackTranscript,
  }) {
    try {
      final cleaned = _stripMarkdownFences(rawText);
      final decoded = jsonDecode(cleaned);
      if (decoded is! Map<String, dynamic>) return null;

      final transcriptRaw = decoded['transcript']?.toString().trim() ?? '';
      final transcript = transcriptRaw.isNotEmpty
          ? transcriptRaw
          : (fallbackTranscript ??
              'Response evaluated without verbatim audio transcript.');

      final bandRaw = (decoded['bandScore'] as num?)?.toDouble();
      final coherenceRaw = (decoded['coherence'] as num?)?.toDouble();
      final pronunciationRaw = (decoded['pronunciation'] as num?)?.toInt();
      if (bandRaw == null || coherenceRaw == null || pronunciationRaw == null) {
        return null;
      }

      final bandScore = _clampBand(bandRaw);
      final coherence = _clampBand(coherenceRaw);
      final pronunciation = pronunciationRaw.clamp(0, 100);
      final lexicalResource =
          _normalizeLexicalResource(decoded['lexicalResource']?.toString());
      final fillerCount = max(
        0,
        (decoded['fillerCount'] as num?)?.toInt() ?? 0,
      );
      final feedbackRaw = decoded['feedback']?.toString().trim() ?? '';
      final feedback = feedbackRaw.isNotEmpty
          ? feedbackRaw
          : 'Clear response structure; continue practicing pacing and lexical variety.';

      return AiSpeakingResult(
        transcript: transcript,
        bandScore: bandScore,
        pronunciation: pronunciation,
        coherence: coherence,
        lexicalResource: lexicalResource,
        fillerCount: fillerCount,
        feedback: feedback,
        modelUsed: modelUsed,
      );
    } catch (_) {
      return null;
    }
  }

  String _stripMarkdownFences(String text) {
    var trimmed = text.trim();
    if (trimmed.startsWith('```')) {
      final firstNewline = trimmed.indexOf('\n');
      if (firstNewline != -1) {
        trimmed = trimmed.substring(firstNewline + 1);
      }
      if (trimmed.endsWith('```')) {
        trimmed = trimmed.substring(0, trimmed.length - 3);
      }
    }
    return trimmed.trim();
  }

  double _clampBand(double value) {
    final clamped = value.clamp(1.0, 6.0);
    return (clamped * 10).round() / 10.0;
  }

  String _normalizeLexicalResource(String? raw) {
    final lower = (raw ?? '').trim().toLowerCase();
    if (lower == 'high') return 'High';
    if (lower == 'low') return 'Low';
    return 'Medium';
  }

  String _extensionFromMimeType(String mimeType) {
    final lower = mimeType.toLowerCase();
    if (lower.contains('wav')) return 'wav';
    if (lower.contains('webm')) return 'webm';
    if (lower.contains('mpeg') || lower.contains('mp3')) return 'mp3';
    if (lower.contains('ogg')) return 'ogg';
    return 'm4a';
  }

  AiSpeakingResult _evaluateLocalStub({
    required String audioStorageKey,
    required int durationSec,
  }) {
    final seed = audioStorageKey.codeUnits.fold<int>(0, (a, b) => a + b);
    const bandOptions = <double>[4.0, 4.5, 5.0, 5.5];
    const coherenceOptions = <double>[4.0, 4.5, 5.0, 5.5];
    const lexicalOptions = <String>['Low', 'Medium', 'High'];

    final bandScore = bandOptions[seed % bandOptions.length];
    final pronunciation = 76 + (seed % 18);
    final coherence =
        coherenceOptions[(seed + durationSec) % coherenceOptions.length];
    final lexicalResource = lexicalOptions[(seed * 3) % lexicalOptions.length];
    final fillerCount = 1 + (seed % 4);

    return AiSpeakingResult(
      transcript:
          'The speaker explains the main academic concept clearly and supports it with relevant examples from the lecture.',
      bandScore: bandScore,
      pronunciation: pronunciation,
      coherence: coherence,
      lexicalResource: lexicalResource,
      fillerCount: fillerCount,
      feedback:
          'Clear main idea and logical transitions; reduce brief pauses between supporting examples.',
      modelUsed: 'local-stub',
    );
  }

  String _buildWritingEvaluationPrompt({
    required String prompt,
    required String responseText,
    String? rubricHint,
  }) {
    final safePrompt = prompt.trim().isEmpty
        ? 'Write a clear, well-structured TOEFL Writing response.'
        : prompt.trim();
    final safeHint = (rubricHint ?? '').trim();
    final hintLine = safeHint.isEmpty ? '' : '\nRubric Hint: $safeHint';

    return '''
Evaluate this TOEFL iBT Writing response on the TOEFL Band 1.0–6.0 scale.
Task Prompt: "$safePrompt"$hintLine

Student Response:
"""
${responseText.trim()}
"""

Return ONLY a valid JSON object with these exact keys:
{
  "bandScore": 4.5,
  "coherence": 4.5,
  "lexicalResource": "Medium",
  "feedback": "Concise, actionable feedback on task completion, email/paragraph structure, coherence, and vocabulary."
}

Constraints:
- bandScore: number between 1.0 and 6.0 (in 0.5 increments preferred)
- coherence: number between 1.0 and 6.0
- lexicalResource: exactly one of "Low", "Medium", "High"
''';
  }

  AiWritingResult? _parseWritingJson(
    String rawText, {
    required String modelUsed,
  }) {
    try {
      final cleaned = _stripMarkdownFences(rawText);
      final decoded = jsonDecode(cleaned);
      if (decoded is! Map<String, dynamic>) return null;

      final bandRaw = (decoded['bandScore'] as num?)?.toDouble();
      if (bandRaw == null) return null;

      final coherenceRaw =
          (decoded['coherence'] as num?)?.toDouble() ?? bandRaw;
      final bandScore = _clampBand(bandRaw);
      final coherence = _clampBand(coherenceRaw);
      final lexicalResource =
          _normalizeLexicalResource(decoded['lexicalResource']?.toString());
      final feedbackRaw = decoded['feedback']?.toString().trim() ?? '';
      final feedback = feedbackRaw.isNotEmpty
          ? feedbackRaw
          : 'Clear writing structure; continue developing supporting details and formal tone.';

      return AiWritingResult(
        bandScore: bandScore,
        coherence: coherence,
        lexicalResource: lexicalResource,
        feedback: feedback,
        modelUsed: modelUsed,
      );
    } catch (_) {
      return null;
    }
  }

  AiWritingResult _evaluateWritingLocalFallback({
    required String responseText,
    String? rubricHint,
  }) {
    final trimmed = responseText.trim();
    final lower = trimmed.toLowerCase();
    final words = trimmed
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList(growable: false);
    final wordCount = words.length;

    // 1. Word count base score (1.0 - 5.0).
    double baseScore;
    if (wordCount < 15) {
      baseScore = 1.5;
    } else if (wordCount < 40) {
      baseScore = 2.5;
    } else if (wordCount < 80) {
      baseScore = 3.5;
    } else if (wordCount < 130) {
      baseScore = 4.5;
    } else {
      baseScore = 5.0;
    }

    // 2. Email / structured writing checks: greeting, body, closing.
    final hasGreeting = RegExp(
      r'^(dear|hello|hi|good morning|good afternoon|good evening|to whom|yth|halo)\b',
      caseSensitive: false,
      multiLine: true,
    ).hasMatch(trimmed);

    final hasClosing = RegExp(
      r'\b(sincerely|regards|best regards|best wishes|warm regards|respectfully|yours truly|yours sincerely|thank you|thanks|hormat saya|terima kasih)\b',
      caseSensitive: false,
    ).hasMatch(lower);

    final sentenceCount = trimmed
        .split(RegExp(r'[.!?]+'))
        .where((s) => s.trim().isNotEmpty)
        .length;
    final hasSubstantialBody = wordCount >= 25 && sentenceCount >= 2;

    var structureBonus = 0.0;
    if (hasGreeting) structureBonus += 0.5;
    if (hasClosing) structureBonus += 0.5;
    if (!hasSubstantialBody && wordCount >= 15) structureBonus -= 0.5;

    final rawBand = (baseScore + structureBonus).clamp(1.0, 6.0);
    final bandScore = ((rawBand * 2).round() / 2.0).clamp(1.0, 6.0);

    // 3. Coherence & lexical resource.
    final connectorMatches = RegExp(
      r'\b(however|therefore|additionally|furthermore|regarding|because|although|since|consequently|moreover)\b',
    ).allMatches(lower).length;

    final rawCoherence =
        (baseScore + (hasGreeting && hasClosing ? 0.5 : 0.0) + (connectorMatches >= 2 ? 0.5 : 0.0))
            .clamp(1.0, 6.0);
    final coherence = ((rawCoherence * 2).round() / 2.0).clamp(1.0, 6.0);

    final uniqueWords = words
        .map((w) => w.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), ''))
        .where((w) => w.isNotEmpty)
        .toSet();
    final uniqueRatio = wordCount == 0 ? 0.0 : uniqueWords.length / wordCount;

    final String lexicalResource;
    if (wordCount >= 60 && (uniqueRatio >= 0.55 || connectorMatches >= 2)) {
      lexicalResource = 'High';
    } else if (wordCount >= 25) {
      lexicalResource = 'Medium';
    } else {
      lexicalResource = 'Low';
    }

    // 4. Constructive feedback.
    final missingParts = <String>[];
    if (!hasGreeting) missingParts.add('greeting/salutation');
    if (!hasSubstantialBody) missingParts.add('developed body details');
    if (!hasClosing) missingParts.add('polite closing');

    final feedbackParts = <String>[
      'Evaluated $wordCount words.',
      if (missingParts.isEmpty)
        'Complete email structure detected (greeting, developed body, and closing).'
      else
        'Consider adding: ${missingParts.join(', ')}.',
      if ((rubricHint ?? '').trim().isNotEmpty)
        'Tip: ${rubricHint!.trim()}',
    ];

    return AiWritingResult(
      bandScore: bandScore,
      coherence: coherence,
      lexicalResource: lexicalResource,
      feedback: feedbackParts.join(' '),
      modelUsed: 'local-stub',
    );
  }
}
