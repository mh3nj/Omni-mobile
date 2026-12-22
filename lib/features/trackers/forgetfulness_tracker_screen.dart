import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

const _kStoreKey = 'omni_forgetfulness';

class _Incident {
  final String id;
  final String whatForgotten;
  final String context_;
  final DateTime time;
  _Incident({required this.id, required this.whatForgotten, this.context_ = '', required this.time});

  Map<String, dynamic> toJson() => {'id': id, 'whatForgotten': whatForgotten, 'context': context_, 'time': time.toIso8601String()};
  factory _Incident.fromJson(Map<String, dynamic> j) => _Incident(
        id: j['id'] as String,
        whatForgotten: j['whatForgotten'] as String,
        context_: (j['context'] as String?) ?? '',
        time: DateTime.parse(j['time'] as String),
      );
}

class ForgetfulnessTrackerScreen extends StatefulWidget {
  const ForgetfulnessTrackerScreen({super.key});

  @override
  State<ForgetfulnessTrackerScreen> createState() => _ForgetfulnessTrackerScreenState();
}

class _ForgetfulnessTrackerScreenState extends State<ForgetfulnessTrackerScreen> {
  List<_Incident> _incidents = [];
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
      _incidents = raw.map(_Incident.fromJson).toList()..sort((a, b) => b.time.compareTo(a.time));
      _loaded = true;
    });
  }

  Future<void> _persist() => LocalStore.instance.setList(_kStoreKey, _incidents.map((i) => i.toJson()).toList());

  Future<void> _add(String what, String ctx) async {
    setState(() {
      _incidents.insert(0, _Incident(id: DateTime.now().microsecondsSinceEpoch.toString(), whatForgotten: what, context_: ctx, time: DateTime.now()));
    });
    await _persist();
  }

  Future<void> _delete(String id) async {
    setState(() => _incidents.removeWhere((i) => i.id == id));
    await _persist();
  }

  void _openAddSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddIncidentSheet(onSubmit: _add),
    );
  }

  String get _trend {
    if (_incidents.length < 4) return 'stable';
    final now = DateTime.now();
    final thisWeek = _incidents.where((i) => now.difference(i.time).inDays < 7).length;
    final lastWeek = _incidents.where((i) => now.difference(i.time).inDays >= 7 && now.difference(i.time).inDays < 14).length;
    if (thisWeek < lastWeek) return 'improving';
    if (thisWeek > lastWeek) return 'worsening';
    return 'stable';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) {
      return Scaffold(
        backgroundColor: c.bgPrimary,
        appBar: AppBar(title: Text(context.t('forgetfulness.title'))),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      backgroundColor: c.bgPrimary,
      appBar: AppBar(title: Text(context.t('forgetfulness.title'))),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: c.bgTertiary, borderRadius: BorderRadius.circular(12)),
                  child: Icon(Icons.psychology_alt_outlined, color: c.brand, size: 19),
                ),
                const SizedBox(width: 12),
                Text(context.t('forgetfulness.title'), style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: c.textPrimary)),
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
                        Text(context.t('forgetfulness.total_incidents'), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                        const SizedBox(height: 6),
                        Text('${_incidents.length}', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: c.textPrimary)),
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
                        Text(context.t('forgetfulness.trend'), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                        const SizedBox(height: 6),
                        Text(context.t('forgetfulness.$_trend'), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: c.textPrimary)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(onPressed: _openAddSheet, icon: const Icon(Icons.add, size: 18), label: Text(context.t('forgetfulness.log_today'))),
            ),
            const SizedBox(height: 22),
            Text(context.t('forgetfulness.history'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
            const SizedBox(height: 10),
            if (_incidents.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 28),
                child: Center(child: Text(context.t('forgetfulness.no_entries'), style: TextStyle(color: c.textMuted))),
              )
            else
              Column(
                children: [
                  for (final i in _incidents)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: OmniCard(
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(i.whatForgotten, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: c.textPrimary)),
                                  if (i.context_.isNotEmpty) Text(i.context_, style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                                  Text(DateFormat('MMM d, HH:mm').format(i.time), style: TextStyle(fontSize: 11, color: c.textMuted)),
                                ],
                              ),
                            ),
                            IconButton(icon: Icon(Icons.close, size: 16, color: c.textMuted), onPressed: () => _delete(i.id)),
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

class _AddIncidentSheet extends StatefulWidget {
  final Future<void> Function(String what, String ctx) onSubmit;
  const _AddIncidentSheet({required this.onSubmit});

  @override
  State<_AddIncidentSheet> createState() => _AddIncidentSheetState();
}

class _AddIncidentSheetState extends State<_AddIncidentSheet> {
  final _whatController = TextEditingController();
  final _contextController = TextEditingController();

  @override
  void dispose() {
    _whatController.dispose();
    _contextController.dispose();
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
            Text(context.t('forgetfulness.log_today'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.textPrimary)),
            const SizedBox(height: 16),
            TextField(
              controller: _whatController,
              autofocus: true,
              decoration: InputDecoration(labelText: context.t('forgetfulness.what_forgotten')),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _contextController,
              decoration: InputDecoration(labelText: context.t('forgetfulness.context_placeholder')),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () async {
                  final what = _whatController.text.trim();
                  if (what.isEmpty) return;
                  await widget.onSubmit(what, _contextController.text.trim());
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
