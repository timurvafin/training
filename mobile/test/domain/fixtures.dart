import 'package:training_tracker/domain/plan.dart';

/// getPlan response shaped as in DATA-CONTRACT.
final planJson = <String, dynamic>{
  'weeks': ['Неделя 1', 'Неделя 2'],
  'days': [
    {
      'day_id': '1',
      'day_name': 'День 1',
      'exercises': [
        {
          'exercise_id': 'lever-row',
          'name': 'Рычажная тяга',
          'note': 'RIR 2',
          'sets': [
            {'is_warmup': true, 'rest': 45, 'byWeek': {'Неделя 1': {'reps': '10', 'weight': '11'}, 'Неделя 2': {'reps': '10', 'weight': '11'}}},
            {'is_warmup': false, 'rest': 120, 'byWeek': {'Неделя 1': {'reps': '8–12', 'weight': '30'}, 'Неделя 2': {'reps': '10', 'weight': '32.5'}}},
            {'is_warmup': false, 'byWeek': {'Неделя 1': {'reps': '8–12', 'weight': '30'}}},
          ],
        },
        {
          'exercise_id': 'Планка',
          'name': 'Планка',
          'sets': [
            {'is_warmup': false, 'byWeek': {'Неделя 1': {'reps': '30', 'weight': 'тонк'}}},
          ],
        },
      ],
    },
    {
      'day_id': 'Кардио 1',
      'day_name': 'Кардио 1',
      'exercises': [
        {
          'exercise_id': 'Кардио зона-2',
          'name': 'Кардио зона-2',
          'sets': [
            {'is_warmup': false, 'byWeek': {'Неделя 1': {'reps': '40 мин', 'weight': ''}}},
          ],
        },
      ],
    },
  ],
};

Plan plan() => Plan.fromJson(planJson, name: 'fullbody');
