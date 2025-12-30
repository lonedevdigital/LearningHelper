import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;

class GeminiService {
  GeminiService({
    required this.apiKey,
    this.model = "gemini-1.5-flash-001",
    this.timeout = const Duration(seconds: 30),
    List<String>? fallbackModels,
  }) : fallbackModels = fallbackModels ??
      const [
        "gemini-1.5-flash-001",
        "gemini-1.5-pro-001",
        "gemini-2.0-flash",
        "gemini-1.5-flash",
        "gemini-1.5-pro",
      ];

  final String apiKey;
  final String model;
  final Duration timeout;
  final List<String> fallbackModels;

  Future<String> generate({
    required String systemPrompt,
    required String userPrompt,
    double temperature = 0.7,
    double topP = 0.9,
    int maxOutputTokens = 800,
  }) async {
    if (apiKey.trim().isEmpty) {
      return "API Key kosong. Pastikan GEMINI_API_KEY sudah diisi di .env.";
    }

    final candidates = <String>[
      model.trim(),
      ...fallbackModels.map((e) => e.trim()),
    ].where((e) => e.isNotEmpty).toList();

    final unique = <String>[];
    for (final m in candidates) {
      if (!unique.contains(m)) unique.add(m);
    }

    String lastError = "Gagal memanggil Gemini.";
    for (final m in unique) {
      final attempt = await _tryGenerateWithModel(
        modelName: m,
        systemPrompt: systemPrompt,
        userPrompt: userPrompt,
        temperature: temperature,
        topP: topP,
        maxOutputTokens: maxOutputTokens,
      );

      if (attempt.success) return attempt.text;

      lastError = attempt.text;
      if (attempt.tryNextModel) continue;

      // error non-model -> stop
      return lastError;
    }

    return lastError;
  }

  Future<_Attempt> _tryGenerateWithModel({
    required String modelName,
    required String systemPrompt,
    required String userPrompt,
    required double temperature,
    required double topP,
    required int maxOutputTokens,
  }) async {
    final normalized = _normalizeModelName(modelName);

    final uri = Uri.parse(
      "https://generativelanguage.googleapis.com/v1beta/$normalized:generateContent?key=$apiKey",
    );

    final body = {
      "contents": [
        {
          "role": "user",
          "parts": [
            {"text": "$systemPrompt\n\nUSER:\n$userPrompt"}
          ]
        }
      ],
      "generationConfig": {
        "temperature": temperature,
        "topP": topP,
        "maxOutputTokens": maxOutputTokens,
      },
    };

    http.Response res;
    try {
      res = await http
          .post(
        uri,
        headers: const {"Content-Type": "application/json"},
        body: jsonEncode(body),
      )
          .timeout(timeout);
    } on TimeoutException {
      return _Attempt.fail(
        "Request timeout. Coba lagi atau kecilkan maxOutputTokens.",
        tryNextModel: false,
      );
    } catch (e) {
      return _Attempt.fail("Gagal request ke Gemini: $e", tryNextModel: false);
    }

    if (res.statusCode != 200) {
      final parsed = _extractErrorMessage(res.body);
      final msg =
          "Gagal memanggil Gemini (HTTP ${res.statusCode}).\n$parsed\n\nModel dicoba: $modelName";

      final lower = msg.toLowerCase();
      final isModelError = res.statusCode == 404 &&
          (lower.contains("not found") ||
              lower.contains("not supported") ||
              lower.contains("unsupported"));

      return _Attempt.fail(msg, tryNextModel: isModelError);
    }

    dynamic data;
    try {
      data = jsonDecode(res.body);
    } catch (e) {
      return _Attempt.fail(
        "Response bukan JSON valid: $e\n${res.body}",
        tryNextModel: false,
      );
    }

    final candidates = data["candidates"];
    if (candidates == null || candidates is! List || candidates.isEmpty) {
      return _Attempt.fail(
        "Tidak ada candidates dari Gemini.\nRaw: ${res.body}\n\nModel dicoba: $modelName",
        tryNextModel: false,
      );
    }

    final content = candidates[0]["content"];
    final parts = content?["parts"];

    if (parts == null || parts is! List || parts.isEmpty) {
      final finishReason = candidates[0]["finishReason"];
      final safety = candidates[0]["safetyRatings"];
      return _Attempt.fail(
        "Jawaban kosong.\nfinishReason: $finishReason\nsafety: $safety\n\nModel dicoba: $modelName",
        tryNextModel: false,
      );
    }

    final buffer = StringBuffer();
    for (final p in parts) {
      final t = p?["text"];
      if (t != null) {
        if (buffer.isNotEmpty) buffer.writeln("\n");
        buffer.write(t.toString());
      }
    }

    final text = buffer.toString().trim();
    if (text.isEmpty) {
      return _Attempt.fail(
        "Jawaban kosong (parts ada tapi tidak berisi text).\n\nModel dicoba: $modelName",
        tryNextModel: false,
      );
    }

    return _Attempt.ok(text);
  }

  String _normalizeModelName(String modelName) {
    final m = modelName.trim();
    if (m.startsWith("models/")) return m;
    return "models/$m";
  }

  String _extractErrorMessage(String body) {
    try {
      final err = jsonDecode(body);
      final errMsg = err?["error"]?["message"];
      if (errMsg != null) return errMsg.toString();
    } catch (_) {}
    return body;
  }
}

class _Attempt {
  final bool success;
  final String text;
  final bool tryNextModel;

  const _Attempt._(this.success, this.text, this.tryNextModel);

  factory _Attempt.ok(String text) => _Attempt._(true, text, false);

  factory _Attempt.fail(String text, {required bool tryNextModel}) =>
      _Attempt._(false, text, tryNextModel);
}
