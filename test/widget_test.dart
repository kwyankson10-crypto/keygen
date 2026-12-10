import 'dart:math';
import 'package:flutter/material.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:keygen/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('password respects length and includes every enabled set', () {
    for (var seed = 0; seed < 200; seed++) {
      final o = GenOptions(length: 8);
      final p = generatePassword(o, Random(seed));
      expect(p.length, 8);
      expect(p, matches(RegExp('[A-Z]')));
      expect(p, matches(RegExp('[a-z]')));
      expect(p, matches(RegExp('[0-9]')));
      expect(p, matches(RegExp(r'[^A-Za-z0-9]')));
    }
  });

  test('digits only and no ambiguous characters', () {
    final o = GenOptions(
        length: 40,
        upper: false,
        lower: false,
        symbols: false,
        avoidAmbiguous: true);
    final p = generatePassword(o, Random(3));
    expect(p, matches(RegExp(r'^[2-9]{40}$')));
  });

  test('no sets selected gives empty password', () {
    final o = GenOptions(
        upper: false, lower: false, digits: false, symbols: false);
    expect(o.valid, isFalse);
    expect(generatePassword(o), '');
  });

  testWidgets('toggles persist and disable empty state', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const KeyGenApp(skipSplash: true));
    await tester.pumpAndSettle();
    expect(find.text('Copy'), findsOneWidget);

    for (final label in ['Uppercase', 'Lowercase', 'Numbers', 'Symbols']) {
      await tester.ensureVisible(find.text(label));
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 3000));
    await tester.pumpAndSettle();
    expect(find.text('Select at least one character type'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('keygen.upper'), isFalse);
  });
}
