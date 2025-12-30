import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'gemini_service.dart';

final geminiServiceProvider = Provider<GeminiService?>((ref) {
  final apiKey = (dotenv.env['GEMINI_API_KEY'] ?? '').trim();
  final model = (dotenv.env['GEMINI_MODEL'] ?? 'gemini-1.5-flash-001').trim();

  if (apiKey.isEmpty) return null;

  return GeminiService(
    apiKey: apiKey,
    model: model,
  );
});

/// Helper function: panggil Gemini dan balikin String.
/// (UI yang pegang loading/output biar simpel)
final geminiAskProvider = Provider<Future<String> Function({
required String systemPrompt,
required String userPrompt,
})>((ref) {
  return ({
    required String systemPrompt,
    required String userPrompt,
  }) async {
    final service = ref.read(geminiServiceProvider);

    if (service == null) {
      return "API Key belum di-set.\n\n"
          "Buat file .env di root project dan isi:\n"
          "GEMINI_API_KEY=ISI_API_KEY_KAMU\n"
          "GEMINI_MODEL=gemini-1.5-flash-001 (opsional)\n\n"
          "Pastikan pubspec.yaml sudah menambahkan assets:\n"
          "flutter:\n"
          "  assets:\n"
          "    - .env\n";
    }

    return service.generate(
      systemPrompt: systemPrompt,
      userPrompt: userPrompt,
      maxOutputTokens: 900,
    );
  };
});
