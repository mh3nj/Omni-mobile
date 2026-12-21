import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/i18n/app_localizations.dart';
import '../../core/storage/local_store.dart';
import '../../theme/app_colors.dart';
import '../../widgets/omni_card.dart';
import 'local_backup_screen.dart' show kAllTrackerKeys;

/// The web app's "Cloud Backup" is, under the hood, a client-side
/// export/import (download a JSON file, re-import it later) rather
/// than a real server sync — there's no cloud credential involved on
/// its side either. This mirrors that honestly: export copies your
/// full data snapshot to the clipboard (so you can paste it into a
/// notes app, cloud drive, anywhere you like) and import reads it back
/// from a pasted blob. No backend, no fake "syncing…" spinner — a
/// server-backed sync would need real credentials this environment
/// doesn't have, and pretending otherwise would be worse than not
/// building it.
class CloudBackupScreen extends StatefulWidget {
  const CloudBackupScreen({super.key});

  @override
  State<CloudBackupScreen> createState() => _CloudBackupScreenState();
}

class _CloudBackupScreenState extends State<CloudBackupScreen> {
  bool _busy = false;

  Future<void> _exportToClipboard() async {
    setState(() => _busy = true);
    await LocalStore.instance.init();
    final snapshot = <String, String?>{};
    for (final key in kAllTrackerKeys) {
      snapshot[key] = LocalStore.instance.getString(key);
    }
    await Clipboard.setData(ClipboardData(text: jsonEncode(snapshot)));
    setState(() => _busy = false);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('cloud.copied'))));
    }
  }

  Future<void> _openImportSheet() async {
    final controller = TextEditingController();
    final c = context.colors;
    await showModalBottomSheet(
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
              Text(context.t('cloud.import'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: c.textPrimary)),
              const SizedBox(height: 6),
              Text(context.t('cloud.import_desc'), style: TextStyle(fontSize: 12.5, color: c.textTertiary)),
              const SizedBox(height: 14),
              TextField(
                controller: controller,
                maxLines: 6,
                decoration: const InputDecoration(hintText: '{"omni_glucose": "...", ...}'),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () async {
                    final raw = controller.text.trim();
                    if (raw.isEmpty) return;
                    try {
                      final decoded = Map<String, dynamic>.from(jsonDecode(raw) as Map);
                      for (final entry in decoded.entries) {
                        if (entry.value is String) {
                          await LocalStore.instance.setString(entry.key, entry.value as String);
                        }
                      }
                      if (ctx.mounted) {
                        Navigator.of(ctx).pop();
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('cloud.import_success'))));
                      }
                    } catch (_) {
                      if (ctx.mounted) {
                        ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(context.t('cloud.import_error'))));
                      }
                    }
                  },
                  child: Text(context.t('cloud.import')),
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
    return Scaffold(
      backgroundColor: c.bgPrimary,
      appBar: AppBar(title: Text(context.t('cloud.title'))),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            OmniCard(
              child: Row(
                children: [
                  Icon(Icons.shield_outlined, color: c.statusGood, size: 22),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(context.t('cloud.data_safe'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
                        Text(context.t('cloud.data_safe_desc'), style: TextStyle(fontSize: 12, color: c.textTertiary)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            OmniCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(context.t('cloud.export'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
                  const SizedBox(height: 4),
                  Text(context.t('cloud.export_desc'), style: TextStyle(fontSize: 12.5, color: c.textTertiary)),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _busy ? null : _exportToClipboard,
                      icon: const Icon(Icons.copy_outlined, size: 16),
                      label: Text(context.t('cloud.export')),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            OmniCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(context.t('cloud.import'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: c.textPrimary)),
                  const SizedBox(height: 4),
                  Text(context.t('cloud.import_desc'), style: TextStyle(fontSize: 12.5, color: c.textTertiary)),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _openImportSheet,
                      icon: const Icon(Icons.paste_outlined, size: 16),
                      label: Text(context.t('cloud.import')),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
