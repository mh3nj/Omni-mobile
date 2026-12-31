import 'package:flutter_test/flutter_test.dart';

import 'package:omni/features/health/health_connect_service.dart';

void main() {
  Map<String, List<Map<String, dynamic>>> emptyCollections() => {
        for (final key in HealthIngestor.templateKeys) key: <Map<String, dynamic>>[],
      };

  Map<String, dynamic> hydration({
    required String id,
    required int modified,
    required double ml,
    String source = 'com.google.android.apps.fitness',
  }) =>
      {
        'type': 'hydration',
        'id': id,
        'source': source,
        'modified': modified,
        'start': 1766400000000,
        'end': 1766400600000,
        'value': ml,
      };

  test('deduplicates by source and record id', () {
    final dedup = <String, dynamic>{};
    final collections = emptyCollections();
    final record = hydration(id: 'rec-1', modified: 1766400000000, ml: 250);

    expect(
      HealthIngestor.applyUpsert(
        record,
        mapping: HealthIngestor.defaultMapping,
        dedup: dedup,
        collections: collections,
      ),
      'added',
    );
    expect(
      HealthIngestor.applyUpsert(
        record,
        mapping: HealthIngestor.defaultMapping,
        dedup: dedup,
        collections: collections,
      ),
      'skipped',
    );
    expect(collections['omni_water']!.length, 1);
    expect(collections['omni_water']!.first['amountMl'], 250);
    expect(dedup.containsKey('com.google.android.apps.fitness|rec-1'), isTrue);
  });

  test('same record id from a different source is stored separately', () {
    final dedup = <String, dynamic>{};
    final collections = emptyCollections();
    final a = hydration(id: 'rec-1', modified: 1766400000000, ml: 250);
    final b = hydration(id: 'rec-1', modified: 1766400000000, ml: 300, source: 'com.other.app');
    HealthIngestor.applyUpsert(a, mapping: HealthIngestor.defaultMapping, dedup: dedup, collections: collections);
    HealthIngestor.applyUpsert(b, mapping: HealthIngestor.defaultMapping, dedup: dedup, collections: collections);
    expect(collections['omni_water']!.length, 2);
    expect(dedup.length, 2);
  });

  test('HLC keeps the newer update and ignores stale ones', () {
    final dedup = <String, dynamic>{};
    final collections = emptyCollections();
    final older = hydration(id: 'rec-2', modified: 1766400000000, ml: 250);
    final newer = hydration(id: 'rec-2', modified: 1766400100000, ml: 500);

    HealthIngestor.applyUpsert(older, mapping: HealthIngestor.defaultMapping, dedup: dedup, collections: collections);
    final updated = HealthIngestor.applyUpsert(
      newer,
      mapping: HealthIngestor.defaultMapping,
      dedup: dedup,
      collections: collections,
    );
    expect(updated, 'updated');
    expect(collections['omni_water']!.length, 1);
    expect(collections['omni_water']!.first['amountMl'], 500);

    final stale = HealthIngestor.applyUpsert(
      hydration(id: 'rec-2', modified: 1766300000000, ml: 100),
      mapping: HealthIngestor.defaultMapping,
      dedup: dedup,
      collections: collections,
    );
    expect(stale, 'skipped');
    expect(collections['omni_water']!.first['amountMl'], 500);
  });

  test('HLC breaks timestamp ties by source and compares padded stamps', () {
    expect(HealthIngestor.hlc(90, 'b'), '000000000000090:b');
    expect(HealthIngestor.compareHlc('000000000000010:a', '000000000000009:z'), greaterThan(0));
    expect(HealthIngestor.compareHlc('000000000000010:b', '000000000000010:a'), greaterThan(0));
    expect(HealthIngestor.compareHlc('000000000000010:a', '000000000000010:a'), 0);
  });

  test('deletion removes the ingested entry by record id', () {
    final dedup = <String, dynamic>{};
    final collections = emptyCollections();
    HealthIngestor.applyUpsert(
      hydration(id: 'rec-3', modified: 1766400000000, ml: 200),
      mapping: HealthIngestor.defaultMapping,
      dedup: dedup,
      collections: collections,
    );
    expect(collections['omni_water']!.length, 1);
    final removed = HealthIngestor.removeRecord('rec-3', dedup: dedup, collections: collections);
    expect(removed, 1);
    expect(collections['omni_water']!.isEmpty, isTrue);
    expect(dedup.isEmpty, isTrue);
  });

  test('mapping off skips records and mapping changes move the entry', () {
    final dedup = <String, dynamic>{};
    final collections = emptyCollections();
    final record = {
      'type': 'steps',
      'id': 'rec-4',
      'source': 'com.google.android.apps.fitness',
      'modified': 1766400000000,
      'start': 1766400000000,
      'end': 1766403600000,
      'value': 4200,
    };

    final off = Map<String, String>.from(HealthIngestor.defaultMapping)..['steps'] = 'off';
    expect(
      HealthIngestor.applyUpsert(record, mapping: off, dedup: dedup, collections: collections),
      'skipped',
    );
    expect(collections['omni_activity']!.isEmpty, isTrue);

    expect(
      HealthIngestor.applyUpsert(
        record,
        mapping: HealthIngestor.defaultMapping,
        dedup: dedup,
        collections: collections,
      ),
      'added',
    );
    expect(collections['omni_activity']!.first['steps'], 4200);

    final moved = Map<String, String>.from(HealthIngestor.defaultMapping)..['steps'] = 'omni_water';
    expect(
      HealthIngestor.applyUpsert(record, mapping: moved, dedup: dedup, collections: collections),
      'added',
    );
    expect(collections['omni_activity']!.isEmpty, isTrue);
    expect(collections['omni_water']!.first['amountMl'], 4200);
  });
}
