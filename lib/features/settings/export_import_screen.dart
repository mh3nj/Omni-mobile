import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/services/data_portability.dart';
import '../../core/services/report_settings.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';

class ExportImportScreen extends StatefulWidget {
  const ExportImportScreen({super.key});

  @override
  State<ExportImportScreen> createState() => _ExportImportScreenState();
}

class _ExportImportScreenState extends State<ExportImportScreen> {
  final Set<String> _selected = kExportGroups.map((g) => g.id).toSet();
  final _from = TextEditingController();
  final _to = TextEditingController();
  final _userName = TextEditingController();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await LocalStore.instance.init();
    final saved = await loadReportSettings();
    if (!mounted) return;
    setState(() {
      _userName.text = saved.userName;
      _from.text = saved.from;
      _to.text = saved.to;
      _selected
        ..clear()
        ..addAll(saved.groups);
    });
  }

  Future<void> _persistReportSettings() {
    return saveReportSettings(
      from: _from.text,
      to: _to.text,
      groups: _selected,
      userName: _userName.text,
    );
  }

  @override
  void dispose() {
    _from.dispose();
    _to.dispose();
    _userName.dispose();
    super.dispose();
  }

  Future<void> _pickDate(TextEditingController controller) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: now.add(const Duration(days: 365)),
      initialDate: DateTime.tryParse(controller.text) ?? now,
    );
    if (picked != null) {
      controller.text = '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
      await _persistReportSettings();
    }
  }

  Future<void> _export(String format) async {
    if (_selected.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('common.select_at_least_one'))));
      return;
    }
    setState(() => _busy = true);
    try {
      await _persistReportSettings();
      await exportToFile(
        context,
        format: format,
        groupIds: _selected,
        from: _from.text.trim().isEmpty ? null : _from.text.trim(),
        to: _to.text.trim().isEmpty ? null : _to.text.trim(),
        userName: _userName.text.trim(),
      );
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${context.t('common.error')}: $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _printDossier() async {
    if (_selected.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('common.select_at_least_one'))));
      return;
    }
    setState(() => _busy = true);
    try {
      await _persistReportSettings();
      if (mounted) await printClinicalDossier(context);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${context.t('common.error')}: $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _importFile() async {
    setState(() => _busy = true);
    try {
      final data = await pickJsonFile();
      if (data == null) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('settings.import_error'))));
        return;
      }
      await importFromJsonMap(data);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('settings.import_success'))));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('settings.import_error'))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _importText() async {
    final text = _paste.text.trim();
    if (text.isEmpty) return;
    try {
      final decoded = jsonDecode(text);
      if (decoded is! Map) throw Exception('Invalid');
      await importFromJsonMap(Map<String, dynamic>.from(decoded));
      _paste.clear();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('settings.import_success'))));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('settings.import_error'))));
    }
  }

  Future<void> _copyJson() async {
    await LocalStore.instance.init();
    final data = exportOmniData(
      groupIds: _selected,
      from: _from.text.trim().isEmpty ? null : _from.text.trim(),
      to: _to.text.trim().isEmpty ? null : _to.text.trim(),
    );
    await Clipboard.setData(ClipboardData(text: jsonEncode(data)));
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('cloud.copied'))));
  }

  final _paste = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      backgroundColor: c.bgPrimary,
      appBar: AppBar(title: Text(context.t('settings.export_data'))),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            OmniCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(context.t('export_formats.title'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: c.textPrimary)),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _userName,
                    decoration: InputDecoration(labelText: context.t('export_doc.patient'), isDense: true),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _from,
                          onTap: () => _pickDate(_from),
                          decoration: InputDecoration(labelText: context.t('settings.from_date'), hintText: 'YYYY-MM-DD', isDense: true),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _to,
                          onTap: () => _pickDate(_to),
                          decoration: InputDecoration(labelText: context.t('settings.to_date'), hintText: 'YYYY-MM-DD', isDense: true),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(context.t('export_doc.period'), style: TextStyle(fontSize: 11, color: c.textMuted)),
                ],
              ),
            ),
            const SizedBox(height: 12),
            OmniCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(context.t('settings.select_trackers'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: c.textPrimary))),
                      TextButton(
                        onPressed: () => setState(() => _selected.addAll(kExportGroups.map((g) => g.id))),
                        child: Text(context.t('settings.select_all')),
                      ),
                      TextButton(
                        onPressed: () => setState(_selected.clear),
                        child: Text(context.t('settings.deselect_all')),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final g in kExportGroups)
                        FilterChip(
                          label: Text(context.t(g.labelKey), style: const TextStyle(fontSize: 11)),
                          selected: _selected.contains(g.id),
                          selectedColor: c.brand,
                          labelStyle: TextStyle(color: _selected.contains(g.id) ? c.brandInk : c.textSecondary),
                          backgroundColor: c.bgTertiary,
                          onSelected: (v) => setState(() {
                            if (v) {
                              _selected.add(g.id);
                            } else {
                              _selected.remove(g.id);
                            }
                          }),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            OmniCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(context.t('settings.export_data'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: c.textPrimary)),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ElevatedButton.icon(
                        onPressed: _busy ? null : _printDossier,
                        icon: const Icon(Icons.print_outlined, size: 16),
                        label: Text(context.t('synergy.print_dossier')),
                      ),
                      ElevatedButton.icon(
                        onPressed: _busy ? null : () => _export('clinical_pdf'),
                        icon: const Icon(Icons.picture_as_pdf_outlined, size: 16),
                        label: Text(context.t('export_formats.pdf')),
                      ),
                      OutlinedButton.icon(onPressed: _busy ? null : () => _export('docx'), icon: const Icon(Icons.description_outlined, size: 16), label: Text(context.t('export_formats.docx'))),
                      OutlinedButton.icon(onPressed: _busy ? null : () => _export('xlsx'), icon: const Icon(Icons.table_chart_outlined, size: 16), label: Text(context.t('export_formats.xlsx'))),
                      OutlinedButton.icon(onPressed: _busy ? null : () => _export('md'), icon: const Icon(Icons.article_outlined, size: 16), label: Text(context.t('export_formats.md'))),
                      OutlinedButton.icon(onPressed: _busy ? null : () => _export('txt'), icon: const Icon(Icons.text_snippet_outlined, size: 16), label: Text(context.t('export_formats.txt'))),
                      OutlinedButton.icon(onPressed: _busy ? null : () => _export('csv'), icon: const Icon(Icons.grid_on_outlined, size: 16), label: Text(context.t('export_formats.csv'))),
                      OutlinedButton.icon(onPressed: _busy ? null : () => _export('json'), icon: const Icon(Icons.data_object, size: 16), label: Text(context.t('export_formats.json'))),
                      OutlinedButton.icon(onPressed: _busy ? null : _copyJson, icon: const Icon(Icons.copy_outlined, size: 16), label: Text(context.t('cloud.export'))),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            OmniCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(context.t('settings.import_data'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: c.textPrimary)),
                  const SizedBox(height: 4),
                  Text(context.t('settings.import_note'), style: TextStyle(fontSize: 11.5, color: c.textTertiary)),
                  const SizedBox(height: 10),
                  ElevatedButton.icon(
                    onPressed: _busy ? null : _importFile,
                    icon: const Icon(Icons.upload_file_outlined, size: 16),
                    label: Text(context.t('settings.import_data')),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _paste,
                    maxLines: 3,
                    decoration: InputDecoration(hintText: context.t('cloud.import_hint'), isDense: true),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(onPressed: _importText, child: Text(context.t('cloud.import'))),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

