import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../theme/app_colors.dart';
import 'quick_log_commands.dart';

/// Quick Log HUD — the mobile counterpart of the web/desktop quick command
/// palette (`w 500`, `bp 120 80`, `caf espresso`, `glu 95`, `wt 74.5`,
/// `slp 7.5 88`, `med iron`). Writes into the same LocalStore collections
/// the trackers and engines read.
Future<void> showQuickLogSheet(BuildContext context, {VoidCallback? onLogged}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _QuickLogSheet(onLogged: onLogged),
  );
}

class _QuickLogSheet extends StatefulWidget {
  final VoidCallback? onLogged;
  const _QuickLogSheet({this.onLogged});

  @override
  State<_QuickLogSheet> createState() => _QuickLogSheetState();
}

class _QuickLogSheetState extends State<_QuickLogSheet> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  String? _feedback;

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _useShortcut(String cmd) {
    _controller.text = cmd;
    _controller.selection = TextSelection.collapsed(offset: cmd.length);
    _focusNode.requestFocus();
  }

  Future<void> _execute() async {
    final raw = _controller.text.trim();
    if (raw.isEmpty) return;
    final outcome = await executeQuickLogCommand(raw, t: (key) => context.t(key));
    if (!mounted) return;
    setState(() => _feedback = outcome.message);
    if (outcome.ok) {
      widget.onLogged?.call();
      Future.delayed(const Duration(milliseconds: 750), () {
        if (mounted && Navigator.of(context).canPop()) Navigator.of(context).pop();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final shortcuts = [
      {'cmd': 'w 500', 'icon': Icons.water_drop_outlined, 'label': context.t('quick_log.water')},
      {'cmd': 'bp 120 80', 'icon': Icons.favorite_outline, 'label': context.t('quick_log.blood_pressure')},
      {'cmd': 'caf 120', 'icon': Icons.local_cafe_outlined, 'label': context.t('quick_log.caffeine')},
      {'cmd': 'glu 95', 'icon': Icons.bloodtype_outlined, 'label': context.t('quick_log.glucose')},
      {'cmd': 'slp 7.5 88', 'icon': Icons.bedtime_outlined, 'label': context.t('dashboard.sleep')},
      {'cmd': 'med iron', 'icon': Icons.medication_outlined, 'label': context.t('quick_log.medication')},
    ];

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border.all(color: c.borderMedium),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
                child: Row(
                  children: [
                    Icon(Icons.bolt, color: c.brand, size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _controller,
                        focusNode: _focusNode,
                        autofocus: true,
                        textInputAction: TextInputAction.done,
                        decoration: InputDecoration(
                          hintText: context.t('quick_log.placeholder'),
                          isDense: true,
                          filled: true,
                          fillColor: c.bgSecondary,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        ),
                        onSubmitted: (_) => _execute(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: _execute,
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      ),
                      child: Text(context.t('quick_log.enter')),
                    ),
                  ],
                ),
              ),
              if (_feedback != null)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: c.accentSoft,
                    border: Border(top: BorderSide(color: c.border)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.check_circle_outline, size: 16, color: c.brand),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _feedback!,
                          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: c.brand),
                        ),
                      ),
                    ],
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.t('quick_log.shortcuts').toUpperCase(),
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.5, color: c.textMuted),
                    ),
                    const SizedBox(height: 10),
                    LayoutBuilder(builder: (context, constraints) {
                      final cols = constraints.maxWidth > 520 ? 3 : 2;
                      final width = (constraints.maxWidth - (cols - 1) * 8) / cols;
                      return Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final s in shortcuts)
                            InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () => _useShortcut(s['cmd'] as String),
                              child: Container(
                                width: width,
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                decoration: BoxDecoration(
                                  color: c.bgSecondary,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: c.border),
                                ),
                                child: Row(
                                  children: [
                                    Icon(s['icon'] as IconData, size: 15, color: c.brand),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            s['cmd'] as String,
                                            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: c.textPrimary),
                                          ),
                                          Text(
                                            s['label'] as String,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(fontSize: 10, color: c.textMuted),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      );
                    }),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
