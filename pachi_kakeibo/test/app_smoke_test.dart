import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pachi_kakeibo/app.dart';
import 'package:pachi_kakeibo/providers/repository_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('初回起動でホームの案内が表示され、店舗画面へ移動できる', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      child: const PachiKakeiboApp(),
    ));
    await tester.pumpAndSettle();

    expect(find.text('まだ記録がありません'), findsOneWidget);
    expect(find.text('収支を記録'), findsOneWidget);

    await tester.tap(find.text('店舗'));
    await tester.pumpAndSettle();
    expect(find.text('店舗管理'), findsOneWidget);
    expect(find.byIcon(Icons.add), findsOneWidget);
  });
}
