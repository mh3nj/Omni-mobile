import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

const _kStoreKey = 'omni_barber';

class _Visit {
  final String id;
  final String barberName;
  final String service;
  final double? cost;
  final DateTime date;

  _Visit({required this.id, required this.barberName, required this.service, this.cost, required this.date});

  Map<String, dynamic> toJson() => {'id': id, 'barberName': barberName, 'service': service, 'cost': cost, 'date': date.toIso8601String()};
  factory _Visit.fromJson(Map<String, dynamic> j) => _Visit(
        id: j['id'] as String,
        barberName: j['barberName'] as String,
        service: j['service'] as String,
        cost: j['cost'] == null ? null : (j['cost'] as num).toDouble(),
        date: DateTime.parse(j['date'] as String),
      );
}

class BarbershopTrackerScreen extends StatefulWidget {
  const BarbershopTrackerScreen({super.key});

  @override
  State<BarbershopTrackerScreen> createState() => _BarbershopTrackerScreenState();
}

class _BarbershopTrackerScreenState extends State<BarbershopTrackerScreen> {
  List<_Visit> _visits = [];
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
      _visits = raw.map(_Visit.fromJson).toList()..sort((a, b) => b.date.compareTo(a.date));
      _loaded = true;
    });
  }

  Future<void> _persist() => LocalStore.instance.setList(_kStoreKey, _visits.map((v) => v.toJson()).toList());

  Future<void> _add(String name, String service, double? cost) async {
    setState(() {
      _visits.insert(0, _Visit(id: DateTime.now().microsecondsSinceEpoch.toString(), barberName: name, service: service, cost: cost, date: DateTime.now()));
    });
    await _persist();
  }

  Future<void> _delete(String id) async {
    setState(() => _visits.removeWhere((v) => v.id == id));
    await _persist();
  }

  void _openAddSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddVisitSheet(onSubmit: _add),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) {
      return Scaffold(
        backgroundColor: c.bgPrimary,
        appBar: AppBar(title: Text(context.t('barber.title'))),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final totalSpent = _visits.fold(0.0, (s, v) => s + (v.cost ?? 0));

    return Scaffold(
      backgroundColor: c.bgPrimary,
      appBar: AppBar(title: Text(context.t('barber.title'))),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: OmniCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(context.t('barber.total_visits'), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                        const SizedBox(height: 6),
                        Text('${_visits.length}', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: c.textPrimary)),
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
                        Text(context.t('barber.total_spent'), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                        const SizedBox(height: 6),
                        Text(totalSpent.toStringAsFixed(0), style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: c.textPrimary)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(onPressed: _openAddSheet, icon: const Icon(Icons.add, size: 18), label: Text(context.t('barber.log_visit'))),
            ),
            const SizedBox(height: 22),
            Text(context.t('barber.visit_history'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
            const SizedBox(height: 10),
            if (_visits.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 28),
                child: Center(child: Text(context.t('barber.no_visits'), style: TextStyle(color: c.textMuted))),
              )
            else
              Column(
                children: [
                  for (final v in _visits)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: OmniCard(
                        child: Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(color: c.bgTertiary, borderRadius: BorderRadius.circular(10)),
                              child: Icon(Icons.content_cut, size: 16, color: c.brand),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('${v.service} · ${v.barberName}', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: c.textPrimary)),
                                  Text(DateFormat('MMM d, y').format(v.date), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                                ],
                              ),
                            ),
                            if (v.cost != null) Text(v.cost!.toStringAsFixed(0), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: c.textSecondary)),
                            IconButton(icon: Icon(Icons.close, size: 16, color: c.textMuted), onPressed: () => _delete(v.id)),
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

class _AddVisitSheet extends StatefulWidget {
  final Future<void> Function(String name, String service, double? cost) onSubmit;
  const _AddVisitSheet({required this.onSubmit});

  @override
  State<_AddVisitSheet> createState() => _AddVisitSheetState();
}

class _AddVisitSheetState extends State<_AddVisitSheet> {
  final _nameController = TextEditingController();
  final _serviceController = TextEditingController();
  final _costController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _serviceController.dispose();
    _costController.dispose();
    super.dispose();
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
            Text(context.t('barber.log_visit'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.textPrimary)),
            const SizedBox(height: 16),
            TextField(controller: _nameController, autofocus: true, decoration: InputDecoration(labelText: context.t('barber.barber_placeholder'))),
            const SizedBox(height: 14),
            TextField(controller: _serviceController, decoration: InputDecoration(labelText: context.t('barber.service_placeholder'))),
            const SizedBox(height: 14),
            TextField(
              controller: _costController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: context.t('barber.cost')),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () async {
                  final name = _nameController.text.trim();
                  final service = _serviceController.text.trim();
                  if (name.isEmpty || service.isEmpty) return;
                  final cost = double.tryParse(_costController.text.trim());
                  await widget.onSubmit(name, service, cost);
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
