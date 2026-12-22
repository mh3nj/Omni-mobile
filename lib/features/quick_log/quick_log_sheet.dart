import 'package:flutter/material.dart';

import 'dart:convert';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../core/storage/omni_data.dart';
import '../../theme/app_colors.dart';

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
    final q = raw.toLowerCase();
    if (q.isEmpty) return;
    final parts = q.split(RegExp(r'\s+'));
    final cmd = parts[0];
    final now = DateTime.now();
    final iso = now.toIso8601String();
    final id = now.millisecondsSinceEpoch.toString();
    final today = '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final hm = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    var ok = true;
    var message = '';

    try {
      if (cmd == 'w' || cmd == 'water') {
        final amt = int.tryParse(parts.length > 1 ? parts[1] : '') ?? 250;
        final safe = amt < 1 ? 1 : amt;
        await OmniData.appendEntry('omni_water', {
          'id': id,
          'amount': safe,
          'date': today,
          'time': hm,
          'timestamp': iso,
          'updatedAt': iso,
        });
        if (mounted) message = '+${safe}ml ${context.t('quick_log.water_logged')}';
      } else if (cmd == 'bp') {
        var sys = 0;
        var dia = 0;
        if (parts.length > 1 && parts[1].contains('/')) {
          final seg = parts[1].split('/');
          sys = int.tryParse(seg[0]) ?? 0;
          dia = seg.length > 1 ? int.tryParse(seg[1]) ?? 0 : 0;
        } else {
          sys = int.tryParse(parts.length > 1 ? parts[1] : '') ?? 0;
          dia = int.tryParse(parts.length > 2 ? parts[2] : '') ?? 0;
        }
        if (sys < 40 || dia < 20) {
          ok = false;
          if (mounted) message = context.t('quick_log.error');
        } else {
          final pulse = parts.length > 3 ? int.tryParse(parts[3]) : null;
          await OmniData.appendEntry('omni_bp', {
            'id': id,
            'systolic': sys,
            'diastolic': dia,
            if (pulse != null) 'pulse': pulse,
            'date': today,
            'time': hm,
            'timestamp': iso,
            'updatedAt': iso,
          });
          if (mounted) message = 'BP $sys/$dia mmHg ${context.t('quick_log.bp_logged')}';
        }
      } else if (cmd == 'caf' || cmd == 'caffeine') {
        var mg = 95;
        var sourceKey = 'caffeine.coffee';
        final arg = parts.length > 1 ? parts[1] : '';
        if (arg == 'espresso') {
          mg = 64;
          sourceKey = 'caffeine.espresso';
        } else if (arg == 'double') {
          mg = 128;
        } else if (arg == 'tea') {
          mg = 47;
          sourceKey = 'caffeine.black_tea';
        } else {
          final parsed = int.tryParse(arg);
          if (parsed != null && parsed > 0) {
            mg = parsed;
            sourceKey = 'caffeine.amount_mg';
          }
        }
        await OmniData.appendEntry('omni_caffeine', {
          'id': id,
          'amount': mg,
          'source': sourceKey,
          'date': today,
          'time': hm,
          'timestamp': iso,
          'updatedAt': iso,
        });
        if (mounted) message = '+${mg}mg ${context.t('quick_log.caffeine_logged')}';
      } else if (cmd == 'glu' || cmd == 'glucose' || cmd == 'g') {
        final val = parts.length > 1 ? double.tryParse(parts[1]) : null;
        if (val == null || val <= 0) {
          ok = false;
          if (mounted) message = context.t('quick_log.error');
        } else {
          final unit = LocalStore.instance.getString('omni_glucose_unit') ?? 'mg/dL';
          await OmniData.appendEntry('omni_glucose', {
            'id': id,
            'value': val,
            'type': now.hour < 10 ? 'fasting' : 'post_meal',
            'unit': unit,
            'date': today,
            'time': hm,
            'timestamp': iso,
            'updatedAt': iso,
            'notes': '',
          });
          if (mounted) message = 'Glucose $val $unit ${context.t('quick_log.glucose_logged')}';
        }
      } else if (cmd == 'wt' || cmd == 'weight') {
        final val = parts.length > 1 ? double.tryParse(parts[1]) : null;
        if (val == null || val <= 0) {
          ok = false;
          if (mounted) message = context.t('quick_log.error');
        } else {
          var imperial = false;
          try {
            final prefsRaw = LocalStore.instance.getString('omni_settings');
            if (prefsRaw != null && prefsRaw.isNotEmpty) {
              final prefs = jsonDecode(prefsRaw);
              if (prefs is Map && prefs['unitSystem'] == 'imperial') imperial = true;
            }
          } catch (_) {}
          final weightKg = imperial ? double.parse((val / 2.20462).toStringAsFixed(1)) : val;
          await OmniData.appendEntry('omni_weight', {
            'id': id,
            'weight': weightKg,
            'date': today,
            'time': hm,
            'timestamp': iso,
            'updatedAt': iso,
          });
          if (mounted) message = 'Weight $val ${imperial ? 'lbs' : 'kg'} ${context.t('quick_log.weight_logged')}';
        }
      } else if (cmd == 'slp' || cmd == 'sleep') {
        final dur = parts.length > 1 ? double.tryParse(parts[1]) : null;
        if (dur == null || dur <= 0) {
          ok = false;
          if (mounted) message = context.t('quick_log.error');
        } else {
          final qualPct = int.tryParse(parts.length > 2 ? parts[2] : '') ?? 80;
          final stars = ((qualPct.clamp(0, 100)) / 20).round().clamp(1, 5);
          final bed = now.subtract(Duration(minutes: (dur * 60).round()));
          String hhmm(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
          await OmniData.appendEntry('omni_sleep', {
            'id': id,
            'date': today,
            'bedtime': hhmm(bed),
            'wakeTime': hhmm(now),
            'duration': dur,
            'quality': stars,
            'timestamp': iso,
            'updatedAt': iso,
            'notes': '',
          });
          message = 'Sleep ${dur}h ($qualPct%)';
        }
      } else if (cmd == 'med' || cmd == 'pill') {
        final name = parts.sublist(1).join(' ');
        if (name.isEmpty) {
          ok = false;
          if (mounted) message = context.t('quick_log.error');
        } else {
          await OmniData.appendEntry('omni_pills', {
            'id': id,
            'name': name,
            'date': today,
            'time': hm,
            'taken': true,
            'timestamp': iso,
            'updatedAt': iso,
          });
          if (mounted) message = 'Pill "$name" ${context.t('quick_log.pill_logged')}';
        }
      } else {
        if (mounted) message = '${context.t('quick_log.executed')}: "$q"';
      }
    } catch (_) {
      ok = false;
      if (mounted) message = context.t('quick_log.error');
    }

    if (!mounted) return;
    setState(() => _feedback = message);
    if (ok) {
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
