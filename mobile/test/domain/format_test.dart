import 'package:flutter_test/flutter_test.dart';
import 'package:training_tracker/domain/format.dart';
import 'package:training_tracker/domain/rest.dart';

void main() {
  test('R-SET-4: reps accept digits only', () {
    expect(digitsOnly('1a2-'), '12');
    expect(digitsOnly(''), '');
  });

  test('R-SET-5: first comma becomes a dot, text kept', () {
    expect(normalizeWeight('62,5'), '62.5');
    expect(normalizeWeight('1,2,3'), '1.2,3');
    expect(normalizeWeight('тонк'), 'тонк');
  });

  test('R-SET-6: «кг» only for a number', () {
    expect(weightUnit('60'), 'кг');
    expect(weightUnit('62.5'), 'кг');
    expect(weightUnit('90lbs'), isNull);
    expect(weightUnit('тонк'), isNull);
    expect(weightUnit(''), isNull);
    expect(weightUnit('1e3'), isNull);
  });

  test('R-CRD-1: planned duration «40 мин» → «40»', () {
    expect(durationFromPlan('40 мин'), '40');
    expect(durationFromPlan('—'), '');
  });

  test('R-TMR-1: rest from the plan, otherwise 90 s', () {
    expect(restSeconds(120), 120);
    expect(restSeconds(null), 90);
  });

  test('R-SET-3: rest label under the set number', () {
    expect(restLabel(120), '120с');
    expect(restLabel(null), '90с');
  });

  test('dates: ymd and dd.mm', () {
    expect(ymd(DateTime(2026, 9, 6)), '2026-09-06');
    expect(ddmm('2026-09-26'), '26.09');
  });
}
