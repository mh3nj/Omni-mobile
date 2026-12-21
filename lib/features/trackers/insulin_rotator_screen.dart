import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

const _kStoreKey = 'omni_insulin';

const _kSites = [
  'abdomen_left', 'abdomen_right', 'thigh_left', 'thigh_right', 'arm_left', 'arm_right',
];

class _Injection {
  final String id;
  final String site;
  final DateTime time;
  _Injection({required this.id, required this.site, required this.time});

  Map<String, dynamic> toJson() => {'id': id, 'site': site, 'time': time.toIso8601String()};
  factory _Injection.fromJson(Map<String, dynamic> j) =>
      _Injection(id: j['id'] as String, site: j['site'] as String, time: DateTime.parse(j['time'] as String));
}

class InsulinRotatorScreen extends StatefulWidget {
  const InsulinRotatorScreen({super.key});

  @override
  State<InsulinRotatorScreen> createState() => _InsulinRotatorScreenState();
}

class _InsulinRotatorScreenState extends State<InsulinRotatorScreen> {
  List<_Injection> _injections = [];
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
      _injections = raw.map(_Injection.fromJson).toList()..sort((a, b) => b.time.compareTo(a.time));
      _loaded = true;
    });
  }

  Future<void> _persist() => LocalStore.instance.setList(_kStoreKey, _injections.map((i) => i.toJson()).toList());

  Future<void> _logInjection(String site) async {
    setState(() {
      _injections.insert(0, _Injection(id: DateTime.now().microsecondsSinceEpoch.toString(), site: site, time: DateTime.now()));
    });
    await _persist();
  }

  Future<void> _delete(String id) async {
    setState(() => _injections.removeWhere((i) => i.id == id));
    await _persist();
  }

  DateTime? _lastUsed(String site) {
    final matches = _injections.where((i) => i.site == site);
    return matches.isEmpty ? null : matches.first.time;
  }

  /// The recommended next site is whichever has gone longest without
  /// use (or hasn't been used at all) — simple rotation logic that
  /// keeps injections spread out, same intent as the web version.
  String get _recommendedSite {
    String? best;
    DateTime? bestTime;
    for (final site in _kSites) {
      final last = _lastUsed(site);
      if (last == null) return site; // never used — always highest priority
      if (bestTime == null || last.isBefore(bestTime)) {
        best = site;
        bestTime = last;
      }
    }
    return best ?? _kSites.first;
  }

  int _countToday(String site) {
    final now = DateTime.now();
    return _injections.where((i) => i.site == site && i.time.year == now.year && i.time.month == now.month && i.time.day == now.day).length;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) {
      return Scaffold(
        backgroundColor: c.bgPrimary,
        appBar: AppBar(title: Text(context.t('insulin.title'))),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final recommended = _recommendedSite;

    return Scaffold(
      backgroundColor: c.bgPrimary,
      appBar: AppBar(title: Text(context.t('insulin.title'))),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: c.brandGradient, begin: Alignment.topLeft, end: Alignment.bottomRight),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(context.t('insulin.recommended').toUpperCase(), style: TextStyle(color: c.brandInk.withOpacity(0.85), fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.5)),
                  const SizedBox(height: 6),
                  Text(context.t('insulin.$recommended'), style: TextStyle(color: c.brandInk, fontSize: 22, fontWeight: FontWeight.w800)),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Text(context.t('insulin.injection_sites'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
            const SizedBox(height: 10),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.6,
              children: [
                for (final site in _kSites)
                  OmniCard(
                    onTap: () => _logInjection(site),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(context.t('insulin.$site'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: c.textPrimary), maxLines: 1, overflow: TextOverflow.ellipsis),
                            ),
                            if (site == recommended)
                              Container(width: 8, height: 8, decoration: BoxDecoration(color: c.brand, shape: BoxShape.circle)),
                          ],
                        ),
                        const Spacer(),
                        Text(
                          _lastUsed(site) == null ? context.t('insulin.never_used') : DateFormat('MMM d').format(_lastUsed(site)!),
                          style: TextStyle(fontSize: 11, color: c.textTertiary),
                        ),
                        if (_countToday(site) > 0) Text('${_countToday(site)}× ${context.t('insulin.today')}', style: TextStyle(fontSize: 10.5, color: c.brand, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 22),
            Text(context.t('insulin.usage_stats'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
            const SizedBox(height: 10),
            if (_injections.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Center(child: Text(context.t('common.no_data'), style: TextStyle(color: c.textMuted))),
              )
            else
              for (final inj in _injections.take(10))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: OmniCard(
                    child: Row(
                      children: [
                        Expanded(child: Text(context.t('insulin.${inj.site}'), style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: c.textPrimary))),
                        Text(DateFormat('MMM d, HH:mm').format(inj.time), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                        IconButton(icon: Icon(Icons.close, size: 16, color: c.textMuted), onPressed: () => _delete(inj.id)),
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
