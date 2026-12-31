import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Writes an exported report to the app's temporary report folder.
/// Returns the file path, or null when storage is unavailable.
Future<String?> saveReportFile(String filename, List<int> bytes) async {
  try {
    final base = await getTemporaryDirectory();
    final dir = Directory('${base.path}${Platform.pathSeparator}omni_reports');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    final file = File('${dir.path}${Platform.pathSeparator}$filename');
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  } catch (_) {
    return null;
  }
}
