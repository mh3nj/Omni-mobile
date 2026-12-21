import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

const _kStoreKey = 'omni_bladder';

class _UrinationLog {
  final String id;
  final String appearance; // clear | cloudy_urine | blood_in_urine
  final bool burning;
  final DateTime time;

  _UrinationLog({required this.id, required this.appearance, this.burning = false, required this.time});

  Map<String, dynamic> toJson() => {'id': id, 'appearance': appearance, 'burning': burning, 'time': time.toIso8601String()};
  factory _UrinationLog.fromJson(Map<String, dynamic> j) => _UrinationLog(
        id: j['id'] as String,
        appearance: j['appearance'] as String,
        burning: (j['burning'] as bool?) ?? false,
        time: DateTime.parse(j['time'] as String),
      );
}

class BladderTrackerScreen extends StatefulWidget {
  const BladderTrackerScreen({super.key});

  @override
  State<BladderTrackerScreen> createState() => _BladderTrackerScreenState();
}

class _BladderTrackerScreenState extends State<BladderTrackerScreen> {
  List<_UrinationLog> _logs = [];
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
      _logs = raw.map(_UrinationLog.fromJson).toList()..sort((a, b) => b.time.compareTo(a.time));
      _loaded = true;
    });
  }

  Future<void> _persist() => LocalStore.instance.setList(_kStoreKey, _logs.map((l) => l.toJson()).toList());

  Future<void> _add(String appearance, bool burning) async {
    setState(() {
      _logs.insert(0, _UrinationLog(id: DateTime.now().microsecondsSinceEpoch.toString(), appearance: appearance, burning: burning, time: DateTime.now()));
    });
    await _persist();
  }

  Future<void> _delete(String id) async {
    setState(() => _logs.removeWhere((l) => l.id == id));
    await _persist();
  }

  bool _isToday(DateTime d) {
    final now = DateTime.now();
    return d.year == now.year && d.month == now.month && d.day == now.day;
  }

  void _openAddSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddUrinationSheet(onSubmit: _add),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) {
      return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    }
    final todayCount = _logs.where((l) => _isToday(l.time)).length;
    final concerning = _logs.where((l) => l.appearance != 'clear' || l.burning).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: c.bgTertiary, borderRadius: BorderRadius.circular(12)),
              child: Icon(Icons.wc_outlined, color: c.brand, size: 19),
            ),
            const SizedBox(width: 12),
            Text(context.t('bladder.title'), style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: c.textPrimary)),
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
                    Text(context.t('bladder.daily_urination'), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                    const SizedBox(height: 6),
                    Text('$todayCount', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: c.textPrimary)),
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
                    Text(context.t('bladder.episodes'), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                    const SizedBox(height: 6),
                    Text('$concerning', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: concerning == 0 ? c.textPrimary : c.statusWarn)),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(onPressed: _openAddSheet, icon: const Icon(Icons.add, size: 18), label: Text(context.t('bladder.add_urination'))),
        ),
        const SizedBox(height: 22),
        if (_logs.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Center(child: Text(context.t('common.no_data'), style: TextStyle(color: c.textMuted))),
          )
        else
          Column(
            children: [
              for (final l in _logs)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: OmniCard(
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                context.t('bladder.${l.appearance}') + (l.burning ? ' · ${context.t('bladder.burning_sensation')}' : ''),
                                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: l.appearance == 'clear' && !l.burning ? c.textPrimary : c.statusWarn),
                              ),
                              Text(DateFormat('MMM d, HH:mm').format(l.time), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                            ],
                          ),
                        ),
                        IconButton(icon: Icon(Icons.close, size: 16, color: c.textMuted), onPressed: () => _delete(l.id)),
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

class _AddUrinationSheet extends StatefulWidget {
  final Future<void> Function(String appearance, bool burning) onSubmit;
  const _AddUrinationSheet({required this.onSubmit});

  @override
  State<_AddUrinationSheet> createState() => _AddUrinationSheetState();
}

class _AddUrinationSheetState extends State<_AddUrinationSheet> {
  String _appearance = 'clear';
  bool _burning = false;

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
            Text(context.t('bladder.add_urination'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.textPrimary)),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              children: [
                for (final a in ['clear', 'cloudy_urine', 'blood_in_urine'])
                  ChoiceChip(
                    label: Text(context.t('bladder.$a')),
                    selected: _appearance == a,
                    onSelected: (_) => setState(() => _appearance = a),
                    selectedColor: c.brand,
                    labelStyle: TextStyle(color: _appearance == a ? c.brandInk : c.textSecondary, fontWeight: FontWeight.w600, fontSize: 12.5),
                    backgroundColor: c.bgTertiary,
                  ),
              ],
            ),
            const SizedBox(height: 12),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(context.t('bladder.burning_sensation'), style: TextStyle(fontSize: 13.5, color: c.textPrimary)),
              value: _burning,
              activeColor: c.brand,
              onChanged: (v) => setState(() => _burning = v),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () async {
                  await widget.onSubmit(_appearance, _burning);
                  if (context.mounted) Navigator.of(context).pop();
                },
                child: Text(context.t('common.save')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
