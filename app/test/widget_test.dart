import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qgram_app/crypto/qgram_crypto.dart';
import 'package:qgram_app/main.dart';

void main() {
  testWidgets('QGram renders core Telegram shell and Crypto Lab badge', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(const QGramApp());
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('QGram'), findsWidgets);
    expect(find.text('PQ'), findsOneWidget);
  });

  test('Pure-Dart 4-tier PQ cryptography round-trip benchmark passes', () async {
    final results = await QGramCryptoEngine.runLocalBenchmark('QGram test 🔐');
    expect(results.length, 4);
    for (final r in results) {
      expect(r.verified, isTrue, reason: '${r.tier} failed round-trip');
    }
    expect(results.where((r) => r.quantumResistant).length, 2);
  });
}
