import 'package:bim_app/screens/leaderboard_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('XP guide lists every way to earn XP', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(onPressed: () => showXpGuide(context), child: const Text('open')),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('⭐ How to earn XP'), findsOneWidget);
    expect(find.text('+10 XP'), findsOneWidget);
    expect(find.text('+5–15 XP'), findsNWidgets(2)); // quiz, Friend Duel
    expect(find.textContaining('Friend Duel'), findsOneWidget);
    expect(find.text('+3 XP'), findsNWidgets(2)); // Spell it word, Bimo Says round
    expect(find.textContaining('Sign Defender'), findsOneWidget);
    expect(find.textContaining('Bimo Says'), findsOneWidget);
  });
}
