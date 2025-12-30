import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../provider/gemini_provider.dart';

class MainScreen extends ConsumerStatefulWidget {
  const MainScreen({super.key});

  @override
  ConsumerState<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends ConsumerState<MainScreen> {
  final TextEditingController _input = TextEditingController();

  // state lokal (simpel)
  bool _loading = false;
  String _output = "";

  // settings lokal (UI only)
  String _style = "Tutor";
  double _detail = 3;
  bool _withExamples = true;
  String _mode = "Tanya Bebas";

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  String _systemPrompt() {
    return """
Kamu adalah Learning Helper (Tutor).
Aturan:
- Jawab dalam Bahasa Indonesia yang sopan, jelas, bertahap.
- Jika pertanyaan kurang konteks, buat asumsi minimal dan sebutkan asumsi.
- Jangan kepanjangan: fokus poin penting dulu.
- Jika diminta kuis/soal, taruh kunci jawaban di bagian paling bawah.

Preferensi:
Gaya: $_style
Tingkat detail: ${_detail.toInt()} dari 5
Contoh: ${_withExamples ? "YA" : "TIDAK"}
Mode: $_mode

Format output:
1) Inti Jawaban (bullet singkat)
2) Penjelasan Bertahap
3) ${_withExamples ? "Contoh" : "Catatan Singkat"}
""";
  }

  String _userPrompt() {
    final t = _input.text.trim();
    if (t.isEmpty) return "Berikan materi belajar dasar tentang pemrograman.";
    return t;
  }

  void _setQuickMode(String mode, {String? template}) {
    setState(() {
      _mode = mode;
      if (template != null) _input.text = template;
    });
  }

  Future<void> _ask() async {
    FocusScope.of(context).unfocus();

    final ask = ref.read(geminiAskProvider);

    setState(() {
      _loading = true;
      _output = "";
    });

    final result = await ask(
      systemPrompt: _systemPrompt(),
      userPrompt: _userPrompt(),
    );

    if (!mounted) return;
    setState(() {
      _loading = false;
      _output = result;
    });
  }

  Future<void> _copy(String text) async {
    if (text.trim().isEmpty) return;
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("Jawaban disalin ke clipboard.")),
    );
  }

  void _clearOutput() {
    setState(() => _output = "");
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    final service = ref.watch(geminiServiceProvider);
    final modelText = service?.model ?? "—";
    final keyOk = service != null;

    return Scaffold(
      appBar: AppBar(
        title: const Text("Learning Helper"),
        actions: [
          IconButton(
            tooltip: "Clear output",
            onPressed: _output.trim().isEmpty ? null : _clearOutput,
            icon: const Icon(Icons.delete_outline_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _HeroHeader(cs: cs),
            const SizedBox(height: 12),

            // Status model + api key
            Card(
              elevation: 0,
              color: cs.surfaceContainerHighest.withOpacity(0.55),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        "Model: $modelText\nStatus API Key: ${keyOk ? "OK" : "BELUM ADA"}",
                      ),
                    ),
                    Icon(
                      keyOk ? Icons.verified_rounded : Icons.warning_amber_rounded,
                      color: keyOk ? Colors.green : Colors.orange,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Input + Quick Actions
            Card(
              elevation: 0,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: _input,
                      minLines: 4,
                      maxLines: 10,
                      decoration: const InputDecoration(
                        labelText: "Masukkan topik / pertanyaan",
                        hintText: "Contoh: Jelaskan perbedaan HTTP dan HTTPS.",
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),

                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _QuickChip(
                          label: "Ringkas",
                          onTap: () => _setQuickMode(
                            "Ringkas",
                            template:
                            "Ringkas materi tentang: (isi topik). Buat poin-poin mudah dipahami.",
                          ),
                        ),
                        _QuickChip(
                          label: "Buat Kuis",
                          onTap: () => _setQuickMode(
                            "Buat Kuis",
                            template:
                            "Buat kuis 5 soal pilihan ganda tentang: (isi topik). Sertakan kunci jawaban.",
                          ),
                        ),
                        _QuickChip(
                          label: "Contoh Soal",
                          onTap: () => _setQuickMode(
                            "Contoh Soal",
                            template:
                            "Buat 3 contoh soal beserta pembahasan tentang: (isi topik).",
                          ),
                        ),
                        _QuickChip(
                          label: "Jelaskan Pelan",
                          onTap: () => _setQuickMode(
                            "Jelaskan Pelan",
                            template:
                            "Jelaskan topik ini pelan-pelan dari nol: (isi topik). Gunakan analogi sederhana.",
                          ),
                        ),
                        _QuickChip(
                          label: "Rencana 7 Hari",
                          onTap: () => _setQuickMode(
                            "Rencana Belajar",
                            template:
                            "Buat rencana belajar 7 hari untuk topik: (isi topik). Tiap hari ada tujuan dan latihan.",
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    FilledButton.icon(
                      onPressed: _loading ? null : _ask,
                      icon: _loading
                          ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                          : const Icon(Icons.send_rounded),
                      label: Text(_loading ? "Memproses..." : "Kirim"),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 12),

            // Settings
            Card(
              elevation: 0,
              color: cs.surfaceContainerHighest.withOpacity(0.35),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      "Pengaturan Jawaban",
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: _style,
                            items: const [
                              DropdownMenuItem(value: "Tutor", child: Text("Tutor")),
                              DropdownMenuItem(value: "Santai", child: Text("Santai")),
                              DropdownMenuItem(value: "Formal", child: Text("Formal")),
                            ],
                            onChanged: (v) => setState(() => _style = v ?? "Tutor"),
                            decoration: const InputDecoration(
                              labelText: "Gaya",
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text("Contoh"),
                            value: _withExamples,
                            onChanged: (v) => setState(() => _withExamples = v),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text("Tingkat detail: ${_detail.toInt()}/5"),
                    Slider(
                      value: _detail,
                      min: 1,
                      max: 5,
                      divisions: 4,
                      label: _detail.toInt().toString(),
                      onChanged: (v) => setState(() => _detail = v),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 12),

            // Output
            Card(
              elevation: 0,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            "Jawaban",
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        IconButton(
                          tooltip: "Copy",
                          onPressed: _output.trim().isEmpty ? null : () => _copy(_output),
                          icon: const Icon(Icons.copy_rounded),
                        ),
                      ],
                    ),
                    Divider(color: cs.outlineVariant.withOpacity(0.6)),
                    if (_loading)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 18),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                            SizedBox(width: 10),
                            Text("Sedang membuat jawaban..."),
                          ],
                        ),
                      )
                    else
                      SelectableText(
                        _output.isEmpty
                            ? "Belum ada output. Tulis pertanyaan lalu tekan Kirim."
                            : _output,
                        style: TextStyle(height: 1.35, color: cs.onSurface),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroHeader extends StatelessWidget {
  const _HeroHeader({required this.cs});
  final ColorScheme cs;

  @override
  Widget build(BuildContext context) {
    final title = Theme.of(context).textTheme.titleLarge;
    final body = Theme.of(context).textTheme.bodyMedium;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          colors: [
            cs.primary.withOpacity(0.16),
            cs.secondary.withOpacity(0.08),
          ],
        ),
        border: Border.all(color: cs.primary.withOpacity(0.15)),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: cs.primary.withOpacity(0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(Icons.school_rounded, color: cs.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("Belajar lebih cepat", style: title),
                const SizedBox(height: 4),
                Text(
                  "Tanya konsep, ringkas materi, bikin kuis, dan rencana belajar dalam satu layar.",
                  style: body,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickChip extends StatelessWidget {
  const _QuickChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Ink(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: cs.primary.withOpacity(0.10),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: cs.primary.withOpacity(0.18)),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: cs.primary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
