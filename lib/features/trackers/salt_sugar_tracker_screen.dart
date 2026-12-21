import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

const _kStoreKey = 'omni_salt_sugar';
const _kSaltLimitG = 5.0;
const _kSugarLimitG = 25.0;

class _SsEntry {
  final String id;
  final String kind; // 'salt' | 'sugar'
  final double grams;
  final DateTime time;
  _SsEntry({required this.id, required this.kind, required this.grams, required this.time});

  Map<String, dynamic> toJson() => {'id': id, 'kind': kind, 'grams': grams, 'time': time.toIso8601String()};
  factory _SsEntry.fromJson(Map<String, dynamic> j) => _SsEntry(
        id: j['id'] as String,
        kind: j['kind'] as String,
        grams: (j['grams'] as num).toDouble(),
        time: DateTime.parse(j['time'] as String),
      );
}

class SaltSugarTrackerScreen extends StatefulWidget {
  const SaltSugarTrackerScreen({super.key});

  @override
  State<SaltSugarTrackerScreen> createState() => _SaltSugarTrackerScreenState();
}

class _SaltSugarTrackerScreenState extends State<SaltSugarTrackerScreen> {
  List<_SsEntry> _entries = [];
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
      _entries = raw.map(_SsEntry.fromJson).toList()..sort((a, b) => b.time.compareTo(a.time));
      _loaded = true;
    });
  }

  Future<void> _persist() => LocalStore.instance.setList(_kStoreKey, _entries.map((e) => e.toJson()).toList());

  bool _isToday(DateTime d) {
    final now = DateTime.now();
    return d.year == now.year && d.month == now.month && d.day == now.day;
  }

  List<_SsEntry> get _todaySalt => _entries.where((e) => e.kind == 'salt' && _isToday(e.time)).toList();
  List<_SsEntry> get _todaySugar => _entries.where((e) => e.kind == 'sugar' && _isToday(e.time)).toList();
  double get _saltTotal => _todaySalt.fold(0.0, (s, e) => s + e.grams);
  double get _sugarTotal => _todaySugar.fold(0.0, (s, e) => s + e.grams);

  Future<void> _add(String kind, double grams) async {
    setState(() {
      _entries.insert(0, _SsEntry(id: DateTime.now().microsecondsSinceEpoch.toString(), kind: kind, grams: grams, time: DateTime.now()));
    });
    await _persist();
  }

  Future<void> _delete(String id) async {
    setState(() => _entries.removeWhere((e) => e.id == id));
    await _persist();
  }

  void _openAddSheet(String kind) {
    final controller = TextEditingController();
    final c = context.colors;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          decoration: BoxDecoration(color: c.surface, borderRadius: const BorderRadius.vertical(top: Radius.circular(24))),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.t('salt_sugar.log_today'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: c.textPrimary)),
              const SizedBox(height: 14),
              TextField(
                controller: controller,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: context.t('salt_sugar.grams')),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () async {
                    final g = double.tryParse(controller.text.trim());
                    if (g == null || g <= 0) return;
                    await _add(kind, g);
                    if (ctx.mounted) Navigator.of(ctx).pop();
                  },
                  child: Text(context.t('common.add')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) {
      return Scaffold(
        backgroundColor: c.bgPrimary,
        appBar: AppBar(title: Text(context.t('salt_sugar.title'))),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      backgroundColor: c.bgPrimary,
      appBar: AppBar(title: Text(context.t('salt_sugar.title'))),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: _LimitCard(label: context.t('salt_sugar.salt'), total: _saltTotal, limit: _kSaltLimitG, onAdd: () => _openAddSheet('salt'))),
            const SizedBox(width: 12),
            Expanded(child: _LimitCard(label: context.t('salt_sugar.sugar'), total: _sugarTotal, limit: _kSugarLimitG, onAdd: () => _openAddSheet('sugar'))),
          ],
        ),
        const SizedBox(height: 22),
        Text(context.t('salt_sugar.intake_history'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 10),
        if (_todaySalt.isEmpty && _todaySugar.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Center(child: Text(context.t('salt_sugar.no_entries'), style: TextStyle(color: c.textMuted))),
          )
        else
          Column(
            children: [
              for (final e in [..._todaySalt, ..._todaySugar]..sort((a, b) => b.time.compareTo(a.time)))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: OmniCard(
                    child: Row(
                      children: [
                        Icon(e.kind == 'salt' ? Icons.grain : Icons.icecream_outlined, size: 16, color: c.brand),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '${context.t('salt_sugar.${e.kind}')} · ${e.grams.toStringAsFixed(1)}g',
                            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: c.textPrimary),
                          ),
                        ),
                        Text(DateFormat('HH:mm').format(e.time), style: TextStyle(fontSize: 12, color: c.textTertiary)),
                        IconButton(icon: Icon(Icons.close, size: 16, color: c.textMuted), onPressed: () => _delete(e.id)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
      ],
        ),
      ),
    );
  }
}

class _LimitCard extends StatelessWidget {
  final String label;
  final double total;
  final double limit;
  final VoidCallback onAdd;
  const _LimitCard({required this.label, required this.total, required this.limit, required this.onAdd});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final over = total > limit;
    final progress = (total / limit).clamp(0.0, 1.0);
    return OmniCard(
      onTap: onAdd,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.textSecondary))),
              Icon(Icons.add_circle_outline, size: 16, color: c.brand),
            ],
          ),
          const SizedBox(height: 8),
          Text('${total.toStringAsFixed(1)}g', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: over ? c.statusBad : c.textPrimary)),
          Text('/ ${limit.toStringAsFixed(0)}g', style: TextStyle(fontSize: 11, color: c.textTertiary)),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 5,
              backgroundColor: c.bgTertiary,
              valueColor: AlwaysStoppedAnimation(over ? c.statusBad : c.brand),
            ),
          ),
        ],
      ),
    );
  }
}
