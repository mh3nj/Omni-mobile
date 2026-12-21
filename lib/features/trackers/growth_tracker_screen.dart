import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

/// Port of the web app's smart/GrowthTracker: four activity types
/// (reading / writing / fun / social) each with their own list under
/// the same storage keys the web app uses.
class GrowthTrackerScreen extends StatefulWidget {
  const GrowthTrackerScreen({super.key});

  @override
  State<GrowthTrackerScreen> createState() => _GrowthTrackerScreenState();
}

class _Entry {
  final String id;
  final String date; // yyyy-MM-dd
  final String title;
  final int amount;
  final int rating; // 1-5 enjoyment/quality
  final String? extra; // topic / activity / person
  final String? notes;
  _Entry({required this.id, required this.date, required this.title, required this.amount, required this.rating, this.extra, this.notes});

  Map<String, dynamic> toJson() => {'id': id, 'date': date, 'title': title, 'amount': amount, 'rating': rating, 'extra': extra, 'notes': notes};
  factory _Entry.fromJson(Map<String, dynamic> j) => _Entry(
        id: j['id'] as String,
        date: j['date'] as String,
        title: j['title'] as String,
        amount: (j['amount'] as num).toInt(),
        rating: (j['rating'] as num).toInt(),
        extra: j['extra'] as String?,
        notes: j['notes'] as String?,
      );
}

class _GrowthTab {
  final String id;
  final IconData icon;
  final String labelKey;
  final String storeKey;
  const _GrowthTab(this.id, this.icon, this.labelKey, this.storeKey);
}

const _kTabs = [
  _GrowthTab('reading', Icons.menu_book_outlined, 'growth.reading', 'omni_readings'),
  _GrowthTab('writing', Icons.edit_outlined, 'growth.writing', 'omni_writings'),
  _GrowthTab('fun', Icons.sports_esports_outlined, 'growth.fun', 'omni_fun_activities'),
  _GrowthTab('social', Icons.group_outlined, 'growth.social', 'omni_social_interactions'),
];

String _todayKey() {
  final d = DateTime.now();
  return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

class _GrowthTrackerScreenState extends State<GrowthTrackerScreen> {
  Map<String, List<_Entry>> _entries = {};
  bool _loaded = false;
  String _activeTab = 'reading';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await LocalStore.instance.init();
    final data = <String, List<_Entry>>{};
    for (final tab in _kTabs) {
      data[tab.id] = LocalStore.instance.getList(tab.storeKey).map(_Entry.fromJson).toList();
    }
    setState(() {
      _entries = data;
      _loaded = true;
    });
  }

  Future<void> _persist(String tabId) async {
    final tab = _kTabs.firstWhere((t) => t.id == tabId);
    await LocalStore.instance.setList(tab.storeKey, _entries[tabId]!.map((e) => e.toJson()).toList());
  }

  Future<void> _add(_Entry e) async {
    setState(() => _entries[_activeTab]!.insert(0, e));
    await _persist(_activeTab);
  }

  Future<void> _delete(String tabId, String id) async {
    setState(() => _entries[tabId]!.removeWhere((e) => e.id == id));
    await _persist(tabId);
  }

  void _openAddSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddEntrySheet(tabId: _activeTab, onSubmit: _add),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!_loaded) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final readings = _entries['reading'] ?? [];
    final writings = _entries['writing'] ?? [];
    final fun = _entries['fun'] ?? [];
    final social = _entries['social'] ?? [];
    final totalPages = readings.fold<int>(0, (s, e) => s + e.amount);
    final totalWords = writings.fold<int>(0, (s, e) => s + e.amount);
    final totalFunHours = fun.fold<int>(0, (s, e) => s + e.amount) / 60.0;
    final weekAgo = DateTime.now().subtract(const Duration(days: 7));
    final thisWeekSocial = social.where((e) {
      final d = DateTime.tryParse(e.date);
      return d != null && !d.isBefore(weekAgo);
    }).length;

    return Scaffold(
      backgroundColor: c.bgPrimary,
      appBar: AppBar(title: Text(context.t('growth.title'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(context.t('growth.title'),
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: c.textPrimary)),
              ),
              ElevatedButton.icon(
                onPressed: _openAddSheet,
                icon: const Icon(Icons.add, size: 18),
                label: Text(context.t('growth.add_entry')),
              ),
            ],
          ),
          const SizedBox(height: 16),

          Row(
            children: [
              Expanded(child: _StatTile(icon: Icons.menu_book_outlined, color: Colors.blue, value: '$totalPages', label: context.t('growth.total_pages'))),
              const SizedBox(width: 10),
              Expanded(child: _StatTile(icon: Icons.edit_outlined, color: Colors.purple, value: '$totalWords', label: context.t('growth.total_words'))),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _StatTile(icon: Icons.sports_esports_outlined, color: Colors.green, value: '${totalFunHours.toStringAsFixed(1)}h', label: context.t('growth.fun_hours'))),
              const SizedBox(width: 10),
              Expanded(child: _StatTile(icon: Icons.group_outlined, color: Colors.orange, value: '$thisWeekSocial', label: context.t('growth.this_week'))),
            ],
          ),
          const SizedBox(height: 20),

          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(color: c.bgTertiary, borderRadius: BorderRadius.circular(12)),
            child: Row(
              children: [
                for (final tab in _kTabs)
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(9),
                      onTap: () => setState(() => _activeTab = tab.id),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: _activeTab == tab.id ? c.surface : Colors.transparent,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Column(
                          children: [
                            Icon(tab.icon, size: 18, color: _activeTab == tab.id ? c.brand : c.textMuted),
                            const SizedBox(height: 2),
                            Text(context.t(tab.labelKey),
                                style: TextStyle(fontSize: 9.5, color: _activeTab == tab.id ? c.brand : c.textMuted, fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          ..._buildList(c),
        ],
      ),
    );
  }

  List<Widget> _buildList(OmniColors c) {
    final list = _entries[_activeTab] ?? [];
    final noKey = _activeTab == 'reading'
        ? 'growth.no_reading'
        : _activeTab == 'writing'
            ? 'growth.no_writing'
            : _activeTab == 'fun'
                ? 'growth.no_fun'
                : 'growth.no_social';
    if (list.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 40),
          child: Column(
            children: [
              Icon(Icons.inbox_outlined, size: 40, color: c.textMuted),
              const SizedBox(height: 8),
              Text(context.t(noKey), style: TextStyle(color: c.textMuted)),
            ],
          ),
        ),
      ];
    }
    final unit = _activeTab == 'reading'
        ? context.t('growth.pages')
        : _activeTab == 'writing'
            ? context.t('growth.words')
            : context.t('growth.minutes');
    return [
      for (final e in list)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: OmniCard(
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(e.title, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: c.textPrimary)),
                      const SizedBox(height: 3),
                      Text('${e.date} · ${e.amount} $unit',
                          style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                      if (e.notes != null && e.notes!.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text('"${e.notes}"', style: TextStyle(fontSize: 11, color: c.textMuted, fontStyle: FontStyle.italic)),
                      ],
                    ],
                  ),
                ),
                Row(
                  children: [
                    for (var i = 0; i < 5; i++)
                      Icon(
                        _activeTab == 'social' ? (i < e.rating ? Icons.favorite : Icons.favorite_border) : (i < e.rating ? Icons.star : Icons.star_border),
                        size: 13,
                        color: _activeTab == 'social' ? Colors.red : Colors.amber,
                      ),
                  ],
                ),
                IconButton(
                  icon: Icon(Icons.close, size: 17, color: c.textMuted),
                  onPressed: () => _delete(_activeTab, e.id),
                ),
              ],
            ),
          ),
        ),
    ];
  }
}

class _StatTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String value;
  final String label;
  const _StatTile({required this.icon, required this.color, required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [color, color.withValues(alpha: 0.7)], begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: Colors.white),
          const SizedBox(height: 10),
          Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Colors.white)),
          const SizedBox(height: 2),
          Text(label, style: TextStyle(fontSize: 10.5, color: Colors.white.withValues(alpha: 0.85))),
        ],
      ),
    );
  }
}

class _AddEntrySheet extends StatefulWidget {
  final String tabId;
  final ValueChanged<_Entry> onSubmit;
  const _AddEntrySheet({required this.tabId, required this.onSubmit});

  @override
  State<_AddEntrySheet> createState() => _AddEntrySheetState();
}

class _AddEntrySheetState extends State<_AddEntrySheet> {
  final _title = TextEditingController();
  final _amount = TextEditingController();
  final _notes = TextEditingController();
  int _rating = 3;
  String _date = _todayKey();

  @override
  void dispose() {
    _title.dispose();
    _amount.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final parts = _date.split('-').map(int.parse).toList();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(parts[0], parts[1], parts[2]),
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (picked != null) {
      setState(() {
        _date = '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
      });
    }
  }

  void _submit() {
    final title = _title.text.trim();
    final amount = int.tryParse(_amount.text.trim()) ?? 0;
    if (title.isEmpty || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('common.fill_fields'))));
      return;
    }
    Navigator.of(context).pop();
    widget.onSubmit(_Entry(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      date: _date,
      title: title,
      amount: amount,
      rating: _rating,
      notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final amountLabel = context.t('growth.duration_minutes');
    final titleHint = widget.tabId == 'reading'
        ? context.t('growth.book_title')
        : widget.tabId == 'writing'
            ? context.t('growth.topic')
            : widget.tabId == 'fun'
                ? context.t('growth.activity')
                : context.t('growth.person');

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: c.surface, borderRadius: const BorderRadius.vertical(top: Radius.circular(20))),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(context.t('growth.add_entry'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.textPrimary)),
                IconButton(icon: Icon(Icons.close, size: 20, color: c.textMuted), onPressed: () => Navigator.of(context).pop()),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _title,
              decoration: InputDecoration(labelText: titleHint, hintText: titleHint, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _amount,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: amountLabel, hintText: amountLabel, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickDate,
                    icon: const Icon(Icons.calendar_today_outlined, size: 16),
                    label: Text(_date),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Text(context.t('growth.enjoyment'), style: TextStyle(fontSize: 13, color: c.textMuted)),
                const SizedBox(width: 8),
                for (var i = 1; i <= 5; i++)
                  IconButton(
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    onPressed: () => setState(() => _rating = i),
                    icon: Icon(i <= _rating ? Icons.star : Icons.star_border, size: 26, color: Colors.amber),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _notes,
              maxLines: 2,
              decoration: InputDecoration(labelText: context.t('growth.notes'), hintText: context.t('growth.notes'), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _submit,
                icon: const Icon(Icons.check, size: 18),
                label: Text(context.t('common.save')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}