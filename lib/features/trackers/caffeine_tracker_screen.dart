import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

const _kStoreKey = 'omni_caffeine';
const _kDailyLimitMg = 400;

class _CaffeineSource {
  final String labelKey;
  final int mg;
  const _CaffeineSource(this.labelKey, this.mg);
}

const _kSources = [
  _CaffeineSource('caffeine.coffee', 95),
  _CaffeineSource('caffeine.espresso', 63),
  _CaffeineSource('caffeine.black_tea', 47),
  _CaffeineSource('caffeine.energy_drink', 80),
  _CaffeineSource('caffeine.green_tea', 28),
  _CaffeineSource('caffeine.soda', 34),
];

class _CaffeineEntry {
  final String id;
  final String sourceKey;
  final int mg;
  final DateTime time;
  _CaffeineEntry({required this.id, required this.sourceKey, required this.mg, required this.time});

  Map<String, dynamic> toJson() => {'id': id, 'sourceKey': sourceKey, 'mg': mg, 'time': time.toIso8601String()};
  factory _CaffeineEntry.fromJson(Map<String, dynamic> j) => _CaffeineEntry(
        id: j['id'] as String,
        sourceKey: j['sourceKey'] as String,
        mg: (j['mg'] as num).toInt(),
        time: DateTime.parse(j['time'] as String),
      );
}

class CaffeineTrackerScreen extends StatefulWidget {
  const CaffeineTrackerScreen({super.key});

  @override
  State<CaffeineTrackerScreen> createState() => _CaffeineTrackerScreenState();
}

class _CaffeineTrackerScreenState extends State<CaffeineTrackerScreen> {
  List<_CaffeineEntry> _entries = [];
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
      _entries = raw.map(_CaffeineEntry.fromJson).toList()..sort((a, b) => b.time.compareTo(a.time));
      _loaded = true;
    });
  }

  Future<void> _persist() => LocalStore.instance.setList(_kStoreKey, _entries.map((e) => e.toJson()).toList());

  bool _isToday(DateTime d) {
    final now = DateTime.now();
    return d.year == now.year && d.month == now.month && d.day == now.day;
  }

  List<_CaffeineEntry> get _todayEntries => _entries.where((e) => _isToday(e.time)).toList();
  int get _todayTotal => _todayEntries.fold(0, (sum, e) => sum + e.mg);

  Future<void> _add(String sourceKey, int mg) async {
    setState(() {
      _entries.insert(0, _CaffeineEntry(id: DateTime.now().microsecondsSinceEpoch.toString(), sourceKey: sourceKey, mg: mg, time: DateTime.now()));
    });
    await _persist();
  }

  Future<void> _delete(String id) async {
    setState(() => _entries.removeWhere((e) => e.id == id));
    await _persist();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) {
      return Scaffold(
        backgroundColor: c.bgPrimary,
        appBar: AppBar(title: Text(context.t('caffeine.title'))),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final overLimit = _todayTotal > _kDailyLimitMg;
    final progress = (_todayTotal / _kDailyLimitMg).clamp(0.0, 1.0);

    return Scaffold(
      backgroundColor: c.bgPrimary,
      appBar: AppBar(title: Text(context.t('caffeine.title'))),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: overLimit ? [c.statusBad, c.statusBad] : c.brandGradient, begin: Alignment.topLeft, end: Alignment.bottomRight),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.t('caffeine.today_caffeine').toUpperCase(), style: TextStyle(color: c.brandInk.withOpacity(0.85), fontSize: 11.5, fontWeight: FontWeight.w700, letterSpacing: 0.5)),
              const SizedBox(height: 6),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text('$_todayTotal', style: TextStyle(color: c.brandInk, fontSize: 36, fontWeight: FontWeight.w800)),
                  const SizedBox(width: 6),
                  Text('mg / $_kDailyLimitMg mg', style: TextStyle(color: c.brandInk.withOpacity(0.85), fontSize: 13)),
                ],
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(value: progress, minHeight: 7, backgroundColor: c.brandInk.withOpacity(0.25), valueColor: AlwaysStoppedAnimation(c.brandInk)),
              ),
              if (overLimit) ...[
                const SizedBox(height: 10),
                Text(context.t('caffeine.exceeds_limit'), style: TextStyle(color: c.brandInk, fontSize: 12, fontWeight: FontWeight.w600)),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text(context.t('caffeine.select_source'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: c.textPrimary)),
        const SizedBox(height: 10),
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.3,
          children: [
            for (final src in _kSources)
              OmniCard(
                onTap: () => _add(src.labelKey, src.mg),
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(context.t(src.labelKey), textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: c.textPrimary)),
                    const SizedBox(height: 4),
                    Text('${src.mg}mg', style: TextStyle(fontSize: 11, color: c.textTertiary)),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 22),
        Text(context.t('caffeine.history'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 10),
        if (_todayEntries.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Center(child: Text(context.t('caffeine.no_entries'), style: TextStyle(color: c.textMuted))),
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
                        Icon(Icons.local_cafe, size: 15, color: c.brand),
                        const SizedBox(width: 10),
                        Expanded(child: Text('${context.t(e.sourceKey)} · ${e.mg}mg', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: c.textPrimary))),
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
