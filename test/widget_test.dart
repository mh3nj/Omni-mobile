import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:omni/app.dart';
import 'package:omni/core/storage/local_store.dart';

void main() {
  testWidgets('Omni app smoke test', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await LocalStore.instance.init();
    await tester.pumpWidget(const OmniApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Omni'), findsOneWidget);
  });
}