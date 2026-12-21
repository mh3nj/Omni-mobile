import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

const _kStoreKey = 'omni_sleep';

class _SleepEntry {
  final String id;
  final DateTime bedtime;
  final DateTime waketime;
  final int quality; // 1-5
  final String notes;

  _SleepEntry({required this.id, required this.bedtime, required this.waketime, required this.quality, this.notes = ''});

  Duration get duration => waketime.difference(bedtime);

  Map<String, dynamic> toJson() => {
        'id': id,
        'bedtime': bedtime.toIso8601String(),
        'waketime': waketime.toIso8601String(),
        'quality': quality,
        'notes': notes,
      };

  factory _SleepEntry.fromJson(Map<String, dynamic> j) => _SleepEntry(
        id: j['id'] as String,
        bedtime: DateTime.parse(j['bedtime'] as String),
        waketime: DateTime.parse(j['waketime'] as String),
        quality: (j['quality'] as num).toInt(),
        notes: (j['notes'] as String?) ?? '',
      );
}

String _fmtDuration(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes % 60;
  return '${h}h ${m}m';
}

class SleepTrackerScreen extends StatefulWidget {
  const SleepTrackerScreen({super.key});

  @override
  State<SleepTrackerScreen> createState() => _SleepTrackerScreenState();
}

class _SleepTrackerScreenState extends State<SleepTrackerScreen> {
  List<_SleepEntry> _entries = [];
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await LocalStore.instance.init();
    final raw = LocalStore.instance.getList(_kStoreKey);
    setState(() {
      _entries = raw.map(_SleepEntry.fromJson).toList()..sort((a, b) => b.bedtime.compareTo(a.bedtime));
      _loaded = true;
    });
  }

  Future<void> _persist() => LocalStore.instance.setList(_kStoreKey, _entries.map((e) => e.toJson()).toList());

  Future<void> _add(DateTime bed, DateTime wake, int quality) async {
    setState(() {
      _entries.insert(0, _SleepEntry(id: DateTime.now().microsecondsSinceEpoch.toString(), bedtime: bed, waketime: wake, quality: quality));
    });
    await _persist();
  }

  Future<void> _delete(String id) async {
    setState(() => _entries.removeWhere((e) => e.id == id));
    await _persist();
  }

  void _openAddSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddSleepSheet(onSubmit: _add),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) {
      return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    }
    final avgMinutes = _entries.isEmpty ? null : _entries.map((e) => e.duration.inMinutes).reduce((a, b) => a + b) / _entries.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: c.bgTertiary, borderRadius: BorderRadius.circular(12)),
              child: Icon(Icons.bedtime_outlined, color: c.brand, size: 19),
            ),
            const SizedBox(width: 12),
            Text(context.t('sleep.title'), style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: c.textPrimary)),
          ],
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: OmniCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.t('sleep.total_sleep'), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                    const SizedBox(height: 6),
                    if (_entries.isEmpty)
                      Text(context.t('common.no_data'), style: TextStyle(fontSize: 13, color: c.textMuted))
                    else
                      Text(_fmtDuration(_entries.first.duration), style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: c.textPrimary)),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OmniCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.t('sleep.avg_sleep'), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                    const SizedBox(height: 6),
                    if (avgMinutes == null)
                      Text(context.t('common.no_data'), style: TextStyle(fontSize: 13, color: c.textMuted))
                    else
                      Text(_fmtDuration(Duration(minutes: avgMinutes.round())), style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: c.textPrimary)),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(onPressed: _openAddSheet, icon: const Icon(Icons.add, size: 18), label: Text(context.t('sleep.add'))),
        ),
        const SizedBox(height: 22),
        Text(context.t('sleep.history'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 10),
        if (_entries.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Center(child: Text(context.t('sleep.no_entries'), style: TextStyle(color: c.textMuted))),
          )
        else
          Column(
            children: [
              for (final e in _entries)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: OmniCard(
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(_fmtDuration(e.duration), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
                                  const SizedBox(width: 8),
                                  Row(children: List.generate(5, (i) => Icon(i < e.quality ? Icons.star : Icons.star_border, size: 12, color: c.brand))),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${DateFormat('MMM d, HH:mm').format(e.bedtime)} → ${DateFormat('HH:mm').format(e.waketime)}',
                                style: TextStyle(fontSize: 11.5, color: c.textTertiary),
                              ),
                            ],
                          ),
                        ),
                        IconButton(icon: Icon(Icons.close, size: 17, color: c.textMuted), onPressed: () => _delete(e.id)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

class _AddSleepSheet extends StatefulWidget {
  final Future<void> Function(DateTime bed, DateTime wake, int quality) onSubmit;
  const _AddSleepSheet({required this.onSubmit});

  @override
  State<_AddSleepSheet> createState() => _AddSleepSheetState();
}

class _AddSleepSheetState extends State<_AddSleepSheet> {
  TimeOfDay _bedtime = const TimeOfDay(hour: 23, minute: 0);
  TimeOfDay _waketime = const TimeOfDay(hour: 7, minute: 0);
  int _quality = 4;

  DateTime _combine(TimeOfDay t, {bool previousDay = false}) {
    final now = DateTime.now();
    final base = previousDay ? now.subtract(const Duration(days: 1)) : now;
    return DateTime(base.year, base.month, base.day, t.hour, t.minute);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        decoration: BoxDecoration(color: c.surface, borderRadius: const BorderRadius.vertical(top: Radius.circular(24))),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(child: Container(width: 36, height: 4, decoration: BoxDecoration(color: c.border, borderRadius: BorderRadius.circular(4)))),
            const SizedBox(height: 18),
            Text(context.t('sleep.add'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.textPrimary)),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _TimePickerField(
                    label: context.t('sleep.bedtime'),
                    time: _bedtime,
                    onTap: () async {
                      final picked = await showTimePicker(context: context, initialTime: _bedtime);
                      if (picked != null) setState(() => _bedtime = picked);
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _TimePickerField(
                    label: context.t('sleep.waketime'),
                    time: _waketime,
                    onTap: () async {
                      final picked = await showTimePicker(context: context, initialTime: _waketime);
                      if (picked != null) setState(() => _waketime = picked);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(context.t('sleep.quality'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.textSecondary)),
            const SizedBox(height: 8),
            Row(
              children: List.generate(5, (i) {
                final filled = i < _quality;
                return GestureDetector(
                  onTap: () => setState(() => _quality = i + 1),
                  child: Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Icon(filled ? Icons.star : Icons.star_border, color: c.brand, size: 28),
                  ),
                );
              }),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () async {
                  final bed = _combine(_bedtime, previousDay: true);
                  final wake = _combine(_waketime);
                  await widget.onSubmit(bed, wake, _quality);
                  if (context.mounted) Navigator.of(context).pop();
                },
                child: Text(context.t('sleep.save')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TimePickerField extends StatelessWidget {
  final String label;
  final TimeOfDay time;
  final VoidCallback onTap;
  const _TimePickerField({required this.label, required this.time, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(border: Border.all(color: c.borderMedium), borderRadius: BorderRadius.circular(12)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(fontSize: 11, color: c.textTertiary)),
            const SizedBox(height: 2),
            Text(time.format(context), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.textPrimary)),
          ],
        ),
      ),
    );
  }
}
