// Contract check: getPlan JSON produced by the real server parser (app/logic.ts parsePlanValues)
// from the spreadsheet's actual layout, with and without the optional «ID» column (ADR-0002).
// Regenerate the fixture when the plan format changes.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:training_tracker/domain/plan.dart';

void main() {
  final fixture = jsonDecode(File('test/fixtures/server_plans.json').readAsStringSync()) as Map<String, dynamic>;

  test('server getPlan without ID column parses; exercise_id falls back to name', () {
    final plan = Plan.fromJson(fixture['plain'] as Map<String, dynamic>, name: 'Восстановление');
    expect(plan.weeks, ['Неделя 1', 'Неделя 2']);
    expect(plan.days.map((d) => d.dayName), ['День 1', 'Кардио 1', 'День 2']);
    expect(plan.days[1].isCardioDay, isTrue);
    final press = plan.days[0].exercises.single;
    expect(press.exerciseId, 'Жим ногами платформы');
    expect(press.sets.first.isWarmup, isTrue);
    expect(press.sets[1].at('Неделя 2')?.weight, '140');
    expect(plan.days[2].exercises.single.sets.first.at('Неделя 1')?.weight, '5lbs');
  });

  test('server getPlan with ID column: slugs become exercise_id, weeks unchanged', () {
    final plan = Plan.fromJson(fixture['withId'] as Map<String, dynamic>, name: 'Восстановление');
    expect(plan.weeks, ['Неделя 1', 'Неделя 2']);
    expect(plan.days[0].exercises.single.exerciseId, 'leg-press');
    expect(plan.days[1].exercises.single.exerciseId, 'cardio-z2');
    expect(plan.days[0].exercises.single.sets[1].at('Неделя 1')?.reps, '12');
  });
}
