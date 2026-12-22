import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import 'parity_kit.dart';
import 'liver_tracker_screen.dart' show OmniGrid;

const _kStore = 'omni_insulin_sites';

class InsulinRotatorScreen extends StatefulWidget {
  const InsulinRotatorScreen({super.key});

  @override
  State<InsulinRotatorScreen> createState() => _InsulinRotatorScreenState();
}

class _InsulinRotatorScreenState extends State<InsulinRotatorScreen> {
  List<Map<String, dynamic>> _sites = [];
  bool _loaded = false;

  static const _siteDefs = [
    ['abdomen_left', 'abdomen', 'left'],
    ['abdomen_right', 'abdomen', 'right'],
    ['arm_left', 'arm', 'left'],
    ['arm_right', 'arm', 'right'],
    ['thigh_left', 'thigh', 'left'],
    ['thigh_right', 'thigh', 'right'],
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await LocalStore.instance.init();
    final raw = readList(_kStore);
    final merged = <Map<String, dynamic>>[];
    for (final def in _siteDefs) {
      final id = def[0];
      final existing = raw.where((e) => e['id'] == id).cast<Map<String, dynamic>?>().firstWhere((e) => true, orElse: () => null);
      merged.add(existing ?? {'id': id, 'name': id, 'area': def[1], 'side': def[2], 'lastUsed': null, 'usageCount': 0});
    }
    if (mounted) setState(() { _sites = merged; _loaded = true; });
  }

  Future<void> _persist() => writeList(_kStore, _sites);

  DateTime? _parse(dynamic v) => v == null ? null : DateTime.tryParse(v.toString());

  Map<String, dynamic>? get _recommended {
    if (_sites.isEmpty) return null;
    final sorted = [..._sites]..sort((a, b) {
        final da = _parse(a['lastUsed']);
        final db = _parse(b['lastUsed']);
        if (da == null && db == null) return ((a['usageCount'] as num?)?.toInt() ?? 0).compareTo((b['usageCount'] as num?)?.toInt() ?? 0);
        if (da == null) return -1;
        if (db == null) return 1;
        final c = da.compareTo(db);
        return c != 0 ? c : ((a['usageCount'] as num?)?.toInt() ?? 0).compareTo((b['usageCount'] as num?)?.toInt() ?? 0);
      });
    return sorted.first;
  }

  Future<void> _logInjection() async {
    final rec = _recommended;
    final res = await showParityForm(
      context,
      titleKey: 'insulin.log_injection',
      fields: [
        FieldDef('site', FieldKind.choice, labelKey: 'insulin.injection_sites', options: [
          for (final s in _sites) FieldOption((s['id'] ?? '').toString(), 'insulin.${(s['id'] ?? '').toString()}'),
        ]),
      ],
      initial: {'site': rec?['id'] ?? 'abdomen_left'},
      saveKey: 'insulin.save',
    );
    if (res == null) return;
    final id = (res['site'] ?? '').toString();
    setState(() {
      final i = _sites.indexWhere((s) => s['id'] == id);
      if (i >= 0) {
        _sites[i] = {
          ..._sites[i],
          'lastUsed': DateTime.now().toIso8601String(),
          'usageCount': ((_sites[i]['usageCount'] as num?)?.toInt() ?? 0) + 1,
        };
      }
    });
    await _persist();
  }

  String _lastUsedLabel(BuildContext context, Map<String, dynamic> s) {
    final d = _parse(s['lastUsed']);
    if (d == null) return context.t('insulin.never_used');
    final days = DateTime.now().difference(d).inDays;
    if (days <= 0) return context.t('insulin.today');
    return '$days ${context.t('insulin.days_ago')}';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    final rec = _recommended;
    final totalUses = _sites.fold<int>(0, (a, s) => a + ((s['usageCount'] as num?)?.toInt() ?? 0));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        parityHeader(context, titleKey: 'insulin.title', icon: Icons.vaccines_outlined),
        const SizedBox(height: 14),
        OmniGrid(children: [
          parityStat(context, label: context.t('insulin.recommended'), value: rec == null ? '—' : context.t('insulin.${rec['id']}')),
          parityStat(context, label: context.t('insulin.last_used'), value: rec == null ? '—' : _lastUsedLabel(context, rec)),
          parityStat(context, label: context.t('insulin.usage_stats'), value: '$totalUses ${context.t('insulin.uses')}'),
          parityStat(context, label: context.t('insulin.injection_sites'), value: '${_sites.length}'),
        ]),
        const SizedBox(height: 14),
        SizedBox(width: double.infinity, child: ElevatedButton.icon(onPressed: _logInjection, icon: const Icon(Icons.add, size: 18), label: Text(context.t('insulin.record_injection')))),
        const SizedBox(height: 14),
        Text(context.t('insulin.injection_sites'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
        const SizedBox(height: 8),
        OmniGrid(children: [
          for (final s in _sites)
            OmniStatBox(
              title: context.t('insulin.${s['id']}'),
              highlight: rec != null && rec['id'] == s['id'],
              lines: [
                '${s['area'] == 'abdomen' ? context.t('insulin.abdomen') : (s['area'] == 'arm' ? context.t('insulin.arm') : context.t('insulin.thigh'))} · ${s['side'] == 'left' ? context.t('insulin.left') : context.t('insulin.right')}',
                '${context.t('insulin.last_used')}: ${_lastUsedLabel(context, s)}',
                '${context.t('insulin.uses')}: ${s['usageCount'] ?? 0}',
              ],
            ),
        ]),
        parityTip(context, 'insulin'),
      ],
    );
  }
}
