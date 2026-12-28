import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:toefl/core/providers/app_providers.dart';
import 'package:toefl/main.dart';

void main() {
  testWidgets('ToeflApp renders Home tab', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: const ToeflApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Hi, Emma'), findsOneWidget);
    expect(find.text('Adaptive TOEFL Warmup'), findsOneWidget);
  });
}
