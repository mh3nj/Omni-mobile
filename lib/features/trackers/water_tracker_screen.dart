import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

const _kStoreKey = 'omni_water';
const _kDailyGoalMl = 2000;
const _kQuickAmounts = [200, 330, 500];

class _WaterEntry {
  final String id;
  final int amountMl;
  final DateTime time;
  _WaterEntry({required this.id, required this.amountMl, required this.time});

  Map<String, dynamic> toJson() => {'id': id, 'amountMl': amountMl, 'time': time.toIso8601String()};
  factory _WaterEntry.fromJson(Map<String, dynamic> j) => _WaterEntry(
        id: j['id'] as String,
        amountMl: (j['amountMl'] as num).toInt(),
        time: DateTime.parse(j['time'] as String),
      );
}

class WaterTrackerScreen extends StatefulWidget {
  const WaterTrackerScreen({super.key});

  @override
  State<WaterTrackerScreen> createState() => _WaterTrackerScreenState();
}

class _WaterTrackerScreenState extends State<WaterTrackerScreen> {
  List<_WaterEntry> _entries = [];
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
      _entries = raw.map(_WaterEntry.fromJson).toList()..sort((a, b) => b.time.compareTo(a.time));
      _loaded = true;
    });
  }

  Future<void> _persist() => LocalStore.instance.setList(_kStoreKey, _entries.map((e) => e.toJson()).toList());

  bool _isToday(DateTime d) {
    final now = DateTime.now();
    return d.year == now.year && d.month == now.month && d.day == now.day;
  }

  List<_WaterEntry> get _todayEntries => _entries.where((e) => _isToday(e.time)).toList();
  int get _todayTotal => _todayEntries.fold(0, (sum, e) => sum + e.amountMl);

  Future<void> _addAmount(int ml) async {
    setState(() {
      _entries.insert(0, _WaterEntry(id: DateTime.now().microsecondsSinceEpoch.toString(), amountMl: ml, time: DateTime.now()));
    });
    await _persist();
  }

  Future<void> _delete(String id) async {
    setState(() => _entries.removeWhere((e) => e.id == id));
    await _persist();
  }

  void _openCustomSheet() {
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
              Text(context.t('water.custom_amount'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: c.textPrimary)),
              const SizedBox(height: 14),
              TextField(
                controller: controller,
                autofocus: true,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: context.t('water.ml')),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () async {
                    final v = int.tryParse(controller.text.trim());
                    if (v == null || v <= 0) return;
                    await _addAmount(v);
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
      return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    }
    final progress = (_todayTotal / _kDailyGoalMl).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: c.bgTertiary, borderRadius: BorderRadius.circular(12)),
              child: Icon(Icons.water_drop_outlined, color: c.brand, size: 19),
            ),
            const SizedBox(width: 12),
            Text(context.t('water.title'), style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: c.textPrimary)),
          ],
        ),
        const SizedBox(height: 18),

        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: c.brandGradient, begin: Alignment.topLeft, end: Alignment.bottomRight),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.t('water.today').toUpperCase(), style: TextStyle(color: c.brandInk.withOpacity(0.85), fontSize: 11.5, fontWeight: FontWeight.w700, letterSpacing: 0.5)),
              const SizedBox(height: 6),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text('$_todayTotal', style: TextStyle(color: c.brandInk, fontSize: 36, fontWeight: FontWeight.w800)),
                  const SizedBox(width: 6),
                  Text('/ $_kDailyGoalMl ${context.t('water.ml')}', style: TextStyle(color: c.brandInk.withOpacity(0.85), fontSize: 13)),
                ],
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 7,
                  backgroundColor: c.brandInk.withOpacity(0.25),
                  valueColor: AlwaysStoppedAnimation(c.brandInk),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        Text(context.t('water.quick_add'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: c.textPrimary)),
        const SizedBox(height: 10),
        Row(
          children: [
            for (final amount in _kQuickAmounts) ...[
              Expanded(
                child: OmniCard(
                  onTap: () => _addAmount(amount),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Column(
                    children: [
                      Icon(Icons.local_drink_outlined, color: c.brand, size: 20),
                      const SizedBox(height: 6),
                      Text('${amount}ml', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: c.textPrimary)),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: OmniCard(
                onTap: _openCustomSheet,
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Column(
                  children: [
                    Icon(Icons.add, color: c.textSecondary, size: 20),
                    const SizedBox(height: 6),
                    Text(context.t('common.add'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: c.textPrimary)),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),

        Text(context.t('water.history'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 10),
        if (_todayEntries.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Center(child: Text(context.t('water.no_entries'), style: TextStyle(color: c.textMuted))),
          )
        else
          Column(
            children: [
              for (final e in _todayEntries)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: OmniCard(
                    child: Row(
                      children: [
                        Icon(Icons.water_drop, size: 16, color: c.brand),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text('${e.amountMl} ${context.t('water.ml')}', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: c.textPrimary)),
                        ),
                        Text(DateFormat('HH:mm').format(e.time), style: TextStyle(fontSize: 12, color: c.textTertiary)),
                        IconButton(
                          icon: Icon(Icons.close, size: 16, color: c.textMuted),
                          onPressed: () => _delete(e.id),
                        ),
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
