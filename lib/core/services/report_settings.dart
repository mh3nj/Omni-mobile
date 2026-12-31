import 'dart:convert';

import '../storage/local_store.dart';
import 'data_portability.dart' show kExportGroups, kFieldKeys;

/// Persistent "Report to doctor" settings shared by the export screen,
/// the doctor brief panel, and the dossier print action.
class ReportSettings {
  final String from;
  final String to;
  final Set<String> groups;
  final String userName;

  const ReportSettings({
    this.from = '',
    this.to = '',
    this.groups = const {},
    this.userName = '',
  });

  bool get hasDateRange => from.trim().isNotEmpty || to.trim().isNotEmpty;

  Map<String, String> get periodLabel =>
      hasDateRange ? {'from': from.trim(), 'to': to.trim()} : const {};

  List<Map<String, String>> get rows {
    final out = <Map<String, String>>[];
    if (from.trim().isNotEmpty)
      out.add({'label': 'from', 'value': from.trim()});
    if (to.trim().isNotEmpty) out.add({'label': 'to', 'value': to.trim()});
    return out;
  }
}

const String kReportFromKey = 'omni_report_from';
const String kReportToKey = 'omni_report_to';
const String kReportGroupsKey = 'omni_report_groups';

ReportSettings loadReportSettingsSync() {
  final from = LocalStore.instance.getString(kReportFromKey) ?? '';
  final to = LocalStore.instance.getString(kReportToKey) ?? '';
  final name = LocalStore.instance.getString('omni_user_name') ?? '';
  var groups = kExportGroups.map((g) => g.id).toSet();
  final raw = LocalStore.instance.getString(kReportGroupsKey);
  if (raw != null && raw.trim().isNotEmpty) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        final selected = decoded.map((e) => e.toString()).toSet();
        // Ignore unknown/stale ids while keeping the user's selection.
        final known = kExportGroups.map((g) => g.id).toSet();
        groups = selected.where(known.contains).toSet();
      }
    } catch (_) {}
  }
  return ReportSettings(from: from, to: to, groups: groups, userName: name);
}

Future<ReportSettings> loadReportSettings() async {
  await LocalStore.instance.init();
  return loadReportSettingsSync();
}

Future<void> saveReportSettings({
  String? from,
  String? to,
  Set<String>? groups,
  String? userName,
}) async {
  await LocalStore.instance.init();
  if (from != null)
    await LocalStore.instance.setString(kReportFromKey, from.trim());
  if (to != null) await LocalStore.instance.setString(kReportToKey, to.trim());
  if (groups != null) {
    final known = kExportGroups.map((g) => g.id).toSet();
    final ordered = [
      for (final g in kExportGroups)
        if (groups.contains(g.id) && known.contains(g.id)) g.id
    ];
    await LocalStore.instance.setString(kReportGroupsKey, jsonEncode(ordered));
  }
  if (userName != null)
    await LocalStore.instance.setString('omni_user_name', userName.trim());
}
