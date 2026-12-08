// test/alternatives_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/alternatives.dart';

void main() {
  test('working sets take the last weights in order, repeating the last', () {
    expect(swapWeights([false, false, false], [40, 45]), [40, 45, 45]);
  });

  test('warm-ups are left unset and do not use up a weight', () {
    expect(swapWeights([true, false, false], [40, 45]), [0, 40, 45]);
  });

  test('no history leaves every weight unset', () {
    expect(swapWeights([false, false], []), [0, 0]);
  });
}