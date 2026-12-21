import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

const _kStoreKey = 'omni_small_intestine';

class _Entry {
  final String id;
  final String notes;
  final DateTime time;
  _Entry({required this.id, required this.notes, required this.time});
  Map<String, dynamic> toJson() => {'id': id, 'notes': notes, 'time': time.toIso8601String()};
  factory _Entry.fromJson(Map<String, dynamic> j) => _Entry(id: j['id'] as String, notes: (j['notes'] as String?) ?? '', time: DateTime.parse(j['time'] as String));
}

class SmallIntestineTrackerScreen extends StatefulWidget {
  const SmallIntestineTrackerScreen({super.key});
  @override
  State<SmallIntestineTrackerScreen> createState() => _SmallIntestineTrackerScreenState();
}

class _SmallIntestineTrackerScreenState extends State<SmallIntestineTrackerScreen> {
  List<_Entry> _entries = [];
  bool _loaded = false;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    await LocalStore.instance.init();
    final raw = LocalStore.instance.getList(_kStoreKey);
    setState(() { _entries = raw.map(_Entry.fromJson).toList()..sort((a, b) => b.time.compareTo(a.time)); _loaded = true; });
  }

  Future<void> _persist() => LocalStore.instance.setList(_kStoreKey, _entries.map((e) => e.toJson()).toList());

  void _addEntry(String notes) {
    setState(() { _entries.insert(0, _Entry(id: DateTime.now().microsecondsSinceEpoch.toString(), notes: notes, time: DateTime.now())); });
    _persist();
  }

  void _delete(String id) { setState(() { _entries.removeWhere((e) => e.id == id); }); _persist(); }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) return const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          Container(width: 40, height: 40, decoration: BoxDecoration(color: c.bgTertiary, borderRadius: BorderRadius.circular(12)), child: Icon(Icons.horizontal_rule_outlined, color: c.brand, size: 19)),
          const SizedBox(width: 12),
          Text(context.t('organs.small_intestine'), style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: c.textPrimary)),
        ]),
        const SizedBox(height: 18),
        SizedBox(width: double.infinity, child: ElevatedButton.icon(onPressed: () => _showAddSheet(), icon: const Icon(Icons.add, size: 18), label: Text(context.t('common.add')))),
        const SizedBox(height: 22),
        if (_entries.isEmpty)
          Padding(padding: const EdgeInsets.symmetric(vertical: 28), child: Center(child: Text(context.t('common.no_entries'), style: TextStyle(color: c.textMuted))))
        else
          Column(children: [
            for (final e in _entries)
              Padding(padding: const EdgeInsets.only(bottom: 8), child: OmniCard(child: Row(children: [
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(e.notes.isEmpty ? context.t('common.notes') : e.notes, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: c.textPrimary)),
                  Text(DateFormat('MMM d, HH:mm').format(e.time), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                ])),
                IconButton(icon: Icon(Icons.close, size: 17, color: c.textMuted), onPressed: () => _delete(e.id)),
              ]))),
          ]),
      ],
    );
  }

  void _showAddSheet() {
    final controller = TextEditingController();
    showModalBottomSheet(context: context, isScrollControlled: true, backgroundColor: Colors.transparent, builder: (_) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(padding: const EdgeInsets.fromLTRB(20, 20, 20, 24), decoration: BoxDecoration(color: context.colors.surface, borderRadius: const BorderRadius.vertical(top: Radius.circular(24))),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          TextField(controller: controller, decoration: InputDecoration(labelText: context.t('glucose.notes')), autofocus: true),
          const SizedBox(height: 18),
          SizedBox(width: double.infinity, child: ElevatedButton(onPressed: () { _addEntry(controller.text.trim()); Navigator.pop(context); }, child: Text(context.t('common.save')))),
        ]),
      ),
    ));
  }
}
