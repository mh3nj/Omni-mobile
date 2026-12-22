import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';
import 'parity_kit.dart';
import 'liver_tracker_screen.dart' show OmniGrid;

const _kStore = 'omni_meditation_sessions';

class AntiStressHubScreen extends StatefulWidget {
  const AntiStressHubScreen({super.key});

  @override
  State<AntiStressHubScreen> createState() => _AntiStressHubScreenState();
}

class _AntiStressHubScreenState extends State<AntiStressHubScreen> {
  List<Map<String, dynamic>> _sessions = [];
  bool _loaded = false;
  int _duration = 5;
  String _type = 'breathing';
  int _stress = 5;
  bool _active = false;
  int _secondsLeft = 300;
  int _breathCount = 0;
  String _breathPhase = 'inhale';
  Timer? _timer;
  Timer? _breathTimer;
  int _phaseTicks = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _breathTimer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    await LocalStore.instance.init();
    final raw = readList(_kStore);
    raw.sort((a, b) => (b['date'] ?? '').toString().compareTo((a['date'] ?? '').toString()));
    if (mounted) setState(() { _sessions = raw; _loaded = true; });
  }

  Future<void> _persist() => writeList(_kStore, _sessions);

  void _start() {
    setState(() {
      _active = true;
      _secondsLeft = _duration * 60;
      _breathCount = 0;
      _breathPhase = 'inhale';
      _phaseTicks = 0;
    });
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() => _secondsLeft = (_secondsLeft - 1).clamp(0, 1 << 30));
      if (_secondsLeft <= 0) _stop();
    });
    _breathTimer?.cancel();
    _breathTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted || !_active) return;
      _phaseTicks++;
      const phases = [('inhale', 4), ('hold', 7), ('exhale', 8)];
      final curIdx = phases.indexWhere((p) => p.$1 == _breathPhase);
      final len = phases[curIdx < 0 ? 0 : curIdx].$2;
      if (_phaseTicks >= len) {
        _phaseTicks = 0;
        setState(() {
          if (curIdx == 0) {
            _breathPhase = 'hold';
          } else if (curIdx == 1) {
            _breathPhase = 'exhale';
          } else {
            _breathPhase = 'inhale';
            _breathCount++;
          }
        });
      }
    });
  }

  Future<void> _stop() async {
    _timer?.cancel();
    _breathTimer?.cancel();
    final elapsed = _duration * 60 - _secondsLeft;
    final shouldSave = elapsed > 30;
    setState(() {
      _active = false;
      _secondsLeft = _duration * 60;
      _breathPhase = 'inhale';
    });
    if (shouldSave) {
      final entry = <String, dynamic>{
        'id': newId(),
        'date': DateTime.now().toIso8601String(),
        'duration': _duration,
        'type': _type,
        'notes': '${context.t('stress.stress_level_before')}: $_stress/10',
      };
      setState(() => _sessions.insert(0, entry));
      await _persist();
    }
  }

  String _typeLabel(BuildContext context, String type) {
    const map = {'breathing': 'stress.breathing', 'meditation': 'stress.meditation', 'yoga': 'stress.yoga'};
    return context.t(map[type] ?? 'stress.breathing');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    final totalMinutes = _sessions.fold<int>(0, (a, s) => a + ((s['duration'] as num?)?.toInt() ?? 0));
    final weekAgo = DateTime.now().subtract(const Duration(days: 7));
    final weekly = _sessions.where((s) {
      final d = DateTime.tryParse((s['date'] ?? '').toString());
      return d != null && d.isAfter(weekAgo);
    }).fold<int>(0, (a, s) => a + ((s['duration'] as num?)?.toInt() ?? 0));
    final last = _sessions.isEmpty ? null : _sessions.first;
    final mins = _secondsLeft ~/ 60;
    final secs = _secondsLeft % 60;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        parityHeader(context, titleKey: 'stress.title', icon: Icons.self_improvement_outlined),
        const SizedBox(height: 14),
        OmniGrid(children: [
          parityStat(context, label: context.t('stress.sessions'), value: '${_sessions.length}'),
          parityStat(context, label: context.t('stress.total_minutes'), value: '$totalMinutes ${context.t('stress.min')}'),
          parityStat(context, label: context.t('stress.weekly_minutes'), value: '$weekly ${context.t('stress.min')}'),
          parityStat(context, label: context.t('stress.last_session'), value: last == null ? '—' : fmtDateShort(context, (last['date'] ?? '').toString())),
        ]),
        const SizedBox(height: 14),
        OmniCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!_active) ...[
                Text('${context.t('stress.stress_level_before')}: $_stress/10', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.textSecondary)),
                Slider(value: _stress.toDouble(), min: 1, max: 10, divisions: 9, onChanged: (v) => setState(() => _stress = v.round())),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [Text(context.t('stress.calm'), style: TextStyle(fontSize: 11, color: c.textTertiary)), Text(context.t('stress.stressed'), style: TextStyle(fontSize: 11, color: c.textTertiary))],
                ),
                const SizedBox(height: 10),
                Text(context.t('stress.session_type'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.textSecondary)),
                const SizedBox(height: 6),
                Wrap(spacing: 6, children: [
                  for (final t in ['breathing', 'meditation', 'yoga'])
                    ChoiceChip(label: Text(_typeLabel(context, t)), selected: _type == t, onSelected: (_) => setState(() => _type = t)),
                ]),
                const SizedBox(height: 10),
                Text('${context.t('stress.duration')}: $_duration ${context.t('stress.min')}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.textSecondary)),
                Slider(value: _duration.toDouble(), min: 1, max: 30, divisions: 29, onChanged: (v) => setState(() { _duration = v.round(); _secondsLeft = _duration * 60; })),
                const SizedBox(height: 6),
                Text(
                  _type == 'meditation' ? context.t('stress.meditation_instruction') : (_type == 'yoga' ? context.t('stress.yoga_instruction') : context.t('stress.breathe')),
                  style: TextStyle(fontSize: 12.5, color: c.textSecondary, height: 1.4),
                ),
                const SizedBox(height: 12),
                SizedBox(width: double.infinity, child: ElevatedButton.icon(onPressed: _start, icon: const Icon(Icons.play_arrow, size: 18), label: Text(context.t('stress.start_session')))),
              ] else ...[
                Center(
                  child: Column(
                    children: [
                      Text('$mins:${secs.toString().padLeft(2, '0')}', style: TextStyle(fontSize: 42, fontWeight: FontWeight.w800, color: c.brand)),
                      const SizedBox(height: 6),
                      Text(_typeLabel(context, _type), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: c.textPrimary)),
                      const SizedBox(height: 10),
                      Text(
                        _type == 'breathing'
                            ? context.t(_breathPhase == 'inhale' ? 'stress.breath_in' : (_breathPhase == 'hold' ? 'stress.hold' : 'stress.breath_out'))
                            : (_type == 'meditation' ? context.t('stress.meditation_instruction') : context.t('stress.yoga_instruction')),
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: c.textPrimary),
                      ),
                      if (_type == 'breathing')
                        Padding(padding: const EdgeInsets.only(top: 6), child: Text('${context.t('stress.breath_count')}: $_breathCount', style: TextStyle(fontSize: 12, color: c.textTertiary))),
                      const SizedBox(height: 14),
                      OutlinedButton.icon(onPressed: _stop, icon: const Icon(Icons.stop, size: 18), label: Text(context.t('stress.stop'))),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text(context.t('stress.quick_relief'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 8),
        OmniGrid(children: [
          for (final k in ['quick_walk', 'calm_music', 'journaling', 'herbal_tea'])
            parityStat(context, label: context.t('stress.$k'), value: context.t('stress.${k}_duration')),
        ]),
        const SizedBox(height: 14),
        Text('${context.t('stress.your_progress')} (${_sessions.length})', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 8),
        if (_sessions.isEmpty)
          Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Center(child: Text(context.t('common.no_entries'), style: TextStyle(color: c.textMuted))))
        else
          for (final s in _sessions)
            Builder(builder: (ctx) {
              final dt = DateTime.tryParse((s['date'] ?? '').toString());
              return parityLogRow(
                ctx,
                title: '${_typeLabel(ctx, (s['type'] ?? 'breathing').toString())} · ${s['duration'] ?? 0} ${ctx.t('stress.min')}',
                subtitle: '${dt == null ? '' : DateFormat('MMM d, y HH:mm').format(dt)}${(s['notes'] ?? '').toString().isNotEmpty ? '\n${s['notes']}' : ''}',
                onDelete: () async {
                  setState(() => _sessions.removeWhere((x) => x['id'] == s['id']));
                  await _persist();
                },
              );
            }),
      ],
    );
  }
}
