import 'package:bim_app/screens/spell_run_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('letters count in order, wrong letters are ignored', () {
    final t = SpellTracker('IBU');
    expect(t.add('B'), SpellStep.ignored);
    expect(t.add('I'), SpellStep.letter);
    expect(t.add('U'), SpellStep.ignored);
    expect(t.add('B'), SpellStep.letter);
    expect(t.add(null), SpellStep.ignored);
    expect(t.add('U'), SpellStep.word);
    expect(t.finished, isTrue);
    expect(t.add('U'), SpellStep.ignored);
  });

  test('a double letter needs the hand to change in between', () {
    final t = SpellTracker('MAAF');
    expect(t.add('M'), SpellStep.letter);
    expect(t.add('A'), SpellStep.letter);
    // Holding A: the stable label doesn't change, but even a repeated
    // report must not count as the second A.
    expect(t.add('A'), SpellStep.ignored);
    expect(t.add(null), SpellStep.ignored); // hand relaxes
    expect(t.add('A'), SpellStep.letter);
    expect(t.add('F'), SpellStep.word);
  });

  test('changing to another sign also allows the double letter', () {
    final t = SpellTracker('SAAT');
    t.add('S');
    t.add('A');
    expect(t.add('E'), SpellStep.ignored); // a wrong sign in between
    expect(t.add('A'), SpellStep.letter);
    expect(t.done, 3);
  });
}
