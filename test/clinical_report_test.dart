import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:omni/core/services/clinical_report.dart';

void main() {
  Map<String, dynamic> sampleData() => {
        'water': [
          {
            'id': '1',
            'amount': 250,
            'amountMl': 250,
            'date': '2026-01-10',
            'time': '08:30',
            'timestamp': '2026-01-10T08:30:00.000',
            'notes': 'Morning glass',
          },
        ],
        'glucose': [
          {
            'id': '2',
            'value': 98,
            'unit': 'mg/dL',
            'date': '2026-01-10',
            'time': '07:15',
            'timestamp': '2026-01-10T07:15:00.000',
          },
        ],
        'bloodPressure': [
          {
            'id': '3',
            'systolic': 120,
            'diastolic': 80,
            'pulse': 72,
            'date': '2026-01-11',
            'time': '09:00',
            'timestamp': '2026-01-11T09:00:00.000',
          },
        ],
      };

  String t(String key) => kReportFallbackLabels[key] ?? key;

  ClinicalReportInput input({Map<String, dynamic>? data}) => ClinicalReportInput(
        data: data ?? sampleData(),
        userName: 'Test User',
        from: '2026-01-01',
        to: '2026-01-31',
        generatedAt: DateTime(2026, 1, 31, 10, 30),
        t: t,
      );

  String zipEntry(List<int> bytes, String name) {
    final archive = ZipDecoder().decodeBytes(bytes);
    final file = archive.files.firstWhere((f) => f.name == name);
    final content = file.readBytes();
    return utf8.decode(content ?? <int>[]);
  }

  test('markdown, text, and csv include the patient and records', () {
    final md = buildClinicalMarkdown(input());
    expect(md, contains('OMNI CLINICAL HEALTH DOSSIER'));
    expect(md, contains('Test User'));
    expect(md, contains('Glucose'));
    expect(md, contains('98'));
    expect(md, contains('Morning glass'));

    final txt = buildClinicalText(input());
    expect(txt, contains('Test User'));
    expect(txt, contains('Blood Pressure'));

    final csv = buildClinicalCsv(input());
    expect(csv, contains('"Water'));
    expect(csv, contains('Morning glass'));

    final html = buildClinicalHtml(input());
    expect(html, contains('<!DOCTYPE html>'));
    expect(html, contains('Test User'));
  });

  test('report still renders when there are no records', () {
    final empty = input(data: {});
    expect(buildClinicalMarkdown(empty), contains('No records in this report.'));
    expect(buildClinicalText(empty), contains('No records in this report.'));
  });

  test('pdf is a valid PDF document', () async {
    final bytes = await buildClinicalPdf(input());
    expect(bytes.length, greaterThan(1000));
    expect(ascii.decode(bytes.sublist(0, 5)), '%PDF-');
  });

  test('docx zip contains OOXML parts and formatted content', () {
    final bytes = buildClinicalDocx(input());
    final archive = ZipDecoder().decodeBytes(bytes);
    final names = archive.files.map((f) => f.name).toSet();
    expect(names, contains('[Content_Types].xml'));
    expect(names, contains('_rels/.rels'));
    expect(names, contains('word/document.xml'));
    expect(names, contains('word/styles.xml'));
    final document = zipEntry(bytes, 'word/document.xml');
    expect(document, contains('<w:tbl>'));
    expect(document, contains('Test User'));
    expect(document, contains('Morning glass'));
    expect(document, contains('2026-01-10'));
    expect(document, contains('1F9D78'));
  });

  test('xlsx zip contains workbook, styles, and tracker sheets', () {
    final bytes = buildClinicalXlsx(input());
    final archive = ZipDecoder().decodeBytes(bytes);
    final names = archive.files.map((f) => f.name).toSet();
    expect(names, contains('[Content_Types].xml'));
    expect(names, contains('xl/workbook.xml'));
    expect(names, contains('xl/styles.xml'));
    expect(names, contains('xl/worksheets/sheet1.xml'));
    expect(names.where((n) => n.startsWith('xl/worksheets/sheet')).length, greaterThanOrEqualTo(4));
    final workbook = zipEntry(bytes, 'xl/workbook.xml');
    expect(workbook, contains('Summary'));
    expect(workbook, contains('Water'));
    final summarySheet = zipEntry(bytes, 'xl/worksheets/sheet1.xml');
    expect(summarySheet, contains('Test User'));
    final trackerSheet = zipEntry(bytes, 'xl/worksheets/sheet2.xml');
    expect(trackerSheet, contains('frozen'));
    expect(trackerSheet, contains('98'));
  });
}
