import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/agent/omni_cli.dart';
import '../../core/i18n/app_localizations.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

class _CliEntry {
  final String input;
  String output;
  _CliEntry(this.input, this.output);
}

/// In-app terminal for the Omni CLI commands.
class OmniCliScreen extends StatefulWidget {
  const OmniCliScreen({super.key});

  @override
  State<OmniCliScreen> createState() => _OmniCliScreenState();
}

class _OmniCliScreenState extends State<OmniCliScreen> {
  final _controller = TextEditingController();
  final _scroll = ScrollController();
  final List<_CliEntry> _entries = [];
  bool _busy = false;

  @override
  void dispose() {
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent, duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
      }
    });
  }

  Future<void> _run([String? preset]) async {
    final cmd = (preset ?? _controller.text).trim();
    if (cmd.isEmpty || _busy) return;
    _controller.clear();
    final entry = _CliEntry(cmd, '');
    setState(() {
      _entries.add(entry);
      _busy = true;
    });
    _scrollToEnd();
    final output = await runOmniCli(cmd);
    if (!mounted) return;
    setState(() {
      entry.output = output;
      _busy = false;
    });
    _scrollToEnd();
  }

  Future<void> _copyAll() async {
    final text = _entries.map((e) => '> ${e.input}\n${e.output}').join('\n\n');
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('ai.tools.copied'))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      backgroundColor: c.bgPrimary,
      appBar: AppBar(
        title: Text(context.t('ai.cli.title')),
        actions: [
          IconButton(tooltip: context.t('ai.tools.copied'), icon: const Icon(Icons.copy_outlined), onPressed: _entries.isEmpty ? null : _copyAll),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: _entries.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        context.t('ai.cli.empty'),
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12.5, color: c.textMuted),
                      ),
                    ),
                  )
                : ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.all(14),
                    itemCount: _entries.length,
                    itemBuilder: (context, i) {
                      final e = _entries[i];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: OmniCard(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('> ${e.input}', style: TextStyle(fontFamily: 'monospace', fontSize: 12.5, fontWeight: FontWeight.w700, color: c.brand)),
                            const SizedBox(height: 6),
                            SelectableText(
                              e.output.isEmpty ? context.t('ai.cli.running') : e.output,
                              style: TextStyle(fontFamily: 'monospace', fontSize: 12, height: 1.35, color: c.textPrimary),
                            ),
                          ],
                        ),
                        ),
                      );
                    },
                  ),
          ),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: c.surface, border: Border(top: BorderSide(color: c.bgTertiary))),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final preset in const ['help', 'summary', 'list', 'tasks', 'log w 250', 'report md'])
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ActionChip(
                            label: Text(preset, style: const TextStyle(fontSize: 11)),
                            visualDensity: VisualDensity.compact,
                            backgroundColor: c.bgTertiary,
                            onPressed: _busy ? null : () => _run(preset),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _controller,
                        enabled: !_busy,
                        style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
                        decoration: InputDecoration(
                          hintText: context.t('ai.cli.hint'),
                          isDense: true,
                          filled: true,
                          fillColor: c.bgTertiary,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                        ),
                        onSubmitted: (_) => _run(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: _busy ? null : _run,
                      child: Text(context.t('ai.cli.run')),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
