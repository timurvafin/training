// Demo mode (`--dart-define=DEMO=1`): an in-memory doPost backend behind http.MockClient,
// with the mock plan of mobile/docs/design/prototype.html. Shows the UI without OAuth or a sheet.

import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'api.dart';
import 'auth.dart';

const demoFromEnv = String.fromEnvironment('DEMO') == '1';

/// Week the demo opens on when the device has no `last_week` yet (as in the prototype).
const demoWeek = 'Неделя 3';

class DemoTokens implements TokenProvider {
  @override
  Future<String> token({bool interactive = false}) async => 'demo';
}

ApiClient demoApi() => ApiClient('https://demo/exec', DemoTokens(), client: MockClient(DemoBackend().handle));

String _n(num v) => v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(1);

/// Weekly weight `base + step·k` for week index k.
String Function(int) _w(num base, [num step = 0]) => (k) => _n(base + step * k);
String Function(int) _fixed(String v) => (_) => v;

typedef _Ex = ({String id, String name, String note, List<(String, String Function(int), int)> warm, (int, String, String Function(int), int) work});

_Ex _e(String id, String name, String note, List<(String, String Function(int), int)> warm, (int, String, String Function(int), int) work) =>
    (id: id, name: name, note: note, warm: warm, work: work);

typedef _DayDef = ({String name, List<_Ex> ex, Set<int> empty, String cardioNote, List<String> dur});

_DayDef _day(String name, List<_Ex> ex, {Set<int> empty = const {}}) =>
    (name: name, ex: ex, empty: empty, cardioNote: '', dur: const []);
_DayDef _cardio(String note, List<String> dur) => (name: 'Кардио 1', ex: const [], empty: const {}, cardioNote: note, dur: dur);

final _plans = <String, (List<String>, List<_DayDef>)>{
  'fullbody': (
    ['Неделя 1', 'Неделя 2', 'Неделя 3', 'Неделя 4 (разгрузка)'],
    [
      _day('День 1', [
        _e('leg-press', 'Жим ногами', 'Отдых 2–3 мин, RIR 2. Поясница прижата к спинке, колени идут по линии стоп, не выпрямлять до щелчка.',
            [('12', _w(60), 60), ('8', _w(90, 5), 90)], (3, '8–10', _w(120, 5), 150)),
        _e('lat-neutral', 'Тяга верхнего блока узким нейтральным хватом', 'Нейтральный хват, лопатки вниз. RIR 2–3, не в отказ.',
            [('12', _w(30), 60)], (3, '10', _w(50, 2.5), 120)),
        _e('hip-thrust', 'Hip thrust', 'Пауза 1 с вверху, отдых 2–3 мин.', [('10', _w(40), 60)], (3, '10–12', _w(80, 5), 150)),
        _e('db-row', 'Тяга гантели в наклоне', '', [], (3, '10', _w(20, 2.5), 90)),
        _e('pallof', 'Pallof press', 'Кор — медленно, 2 с удержание.', [], (2, '12', _fixed('резинка'), 60)),
      ]),
      _day('День 2', [
        _e('band-shoulders', 'Разминка плеч резинкой', 'Обязательно перед жимами. Без боли.', [], (2, '15', _fixed('резинка'), 45)),
        _e('rdl', 'Румынская тяга', 'Поясница нейтральная, гриф по бёдрам. RIR 2.', [('10', _w(40), 60)], (3, '8', _w(70, 5), 150)),
        _e('machine-press', 'Жим вверх в тренажёре', 'Нейтральный хват, RIR 2–3.', [('12', _w(15), 60)], (3, '8–12', _w(30, 2.5), 120)),
        _e('cable-row', 'Тяга горизонтального блока', '', [('12', _w(35), 60)], (3, '10', _w(55, 2.5), 120)),
        _e('face-pull', 'Face pull', 'Локти выше кистей. Вес подбери сам.', [], (3, '15', _fixed(''), 60)),
      ]),
      _day('День 3', empty: {3}, [
        _e('goblet', 'Гоблет-присед', 'Пятки на полу, глубина без боли.', [('10', _w(12), 60)], (3, '10', _w(20, 2), 120)),
        _e('leg-curl', 'Сгибание ног лёжа', '', [], (3, '12', (k) => '${70 + 10 * k}lbs', 90)),
        _e('reverse-lunge', 'Выпады назад', 'Короткий шаг, опора рядом.', [], (2, '10', _w(12), 90)),
        _e('triceps', 'Разгибание на трицепс', '', [], (2, '12–15', _w(25, 2.5), 60)),
      ]),
      _cardio('Зона 2: можно говорить фразами. Пульс ~120–130.', ['40 мин', '40 мин', '45 мин', '45 мин']),
    ],
  ),
  'Восстановление': (
    ['Неделя 1', 'Неделя 2'],
    [
      _day('День 1', [
        _e('band-shoulders', 'Разминка плеч резинкой', '', [], (2, '15', _fixed('резинка'), 45)),
        _e('leg-press', 'Жим ногами', 'Лёгкий вес, RIR 4.', [], (2, '12', _w(80, 5), 120)),
        _e('lat', 'Тяга верхнего блока', '', [], (2, '12', _w(40, 2.5), 90)),
      ]),
      _cardio('Спокойный темп.', ['30 мин', '30 мин']),
    ],
  ),
};

/// getPlan JSON (DATA-CONTRACT) of a demo plan.
Map<String, dynamic> _planJson(String name) {
  final (weeks, days) = _plans[name]!;
  Map<String, dynamic> set(bool warm, int rest, String reps, String Function(int) weight, Set<int> empty) => {
        'is_warmup': warm,
        'rest': rest,
        'byWeek': {
          for (final (k, wk) in weeks.indexed)
            if (!empty.contains(k)) wk: {'reps': reps, 'weight': weight(k)},
        },
      };
  return {
    'plan': name,
    'weeks': weeks,
    'days': [
      for (final (i, d) in days.indexed)
        {
          'day_id': d.dur.isEmpty ? '${i + 1}' : d.name,
          'day_name': d.name,
          'exercises': d.dur.isEmpty
              ? [
                  for (final e in d.ex)
                    {
                      'exercise_id': e.id,
                      'name': e.name,
                      'note': e.note,
                      'sets': [
                        for (final (reps, weight, rest) in e.warm) set(true, rest, reps, weight, d.empty),
                        for (var s = 0; s < e.work.$1; s++) set(false, e.work.$4, e.work.$2, e.work.$3, d.empty),
                      ],
                    },
                ]
              : [
                  {
                    'exercise_id': 'cardio-z2',
                    'name': 'Кардио зона-2',
                    'note': d.cardioNote,
                    'sets': [
                      {
                        'is_warmup': false,
                        'byWeek': {for (final (k, wk) in weeks.indexed) wk: {'reps': d.dur[k], 'weight': ''}},
                      },
                    ],
                  },
                ],
        },
    ],
  };
}

/// Server state: fact per `plan|week` → `{day: fact}` (getProgress shape), seen session_ids.
class DemoBackend {
  DemoBackend() {
    // Weeks 1–2 fully done, week 3 — День 1 (as the prototype's seed).
    const dates = [
      ['2026-09-10', '2026-09-12', '2026-09-14', '2026-09-15'],
      ['2026-09-17', '2026-09-19', '2026-09-21', '2026-09-22'],
      ['2026-09-24'],
    ];
    final plan = _planJson('fullbody');
    final weeks = plan['weeks'] as List;
    for (final (wk, row) in dates.indexed) {
      for (final (di, date) in row.indexed) {
        final day = (plan['days'] as List)[di] as Map<String, dynamic>;
        final name = day['day_name'] as String;
        final sid = 'demo-$wk-$di';
        _seen.add(sid);
        _week('fullbody', weeks[wk] as String)[name] = name.startsWith('Кардио')
            ? {'cardio': true, 'session_id': sid, 'date': date, 'feel': wk > 0 ? '6' : '', 'sets': [],
                'type': wk > 0 ? 'Эллипс' : 'Беговая дорожка', 'duration': '40', 'hr': '126', 'rpe': '7', 'note': ''}
            : {
                'session_id': sid,
                'date': date,
                'feel': '${[6, 7, 8][di]}',
                'status': 'completed',
                'sets': [
                  for (final e in day['exercises'] as List)
                    for (final (i, s) in (e['sets'] as List).indexed)
                      if ((s['byWeek'] as Map)[weeks[wk]] case final Map cell)
                        {
                          'exercise': e['name'],
                          'exercise_id': e['exercise_id'],
                          'set_index': '${i + 1}',
                          'is_warmup': s['is_warmup'] == true ? 'yes' : '',
                          'reps': (cell['reps'] as String).split('–').last,
                          'weight': cell['weight'],
                          'rpe': s['is_warmup'] == true ? '' : '8',
                          'note': '',
                        },
                ],
              };
      }
    }
  }

  final _fact = <String, Map<String, Map<String, dynamic>>>{};
  final _seen = <String>{};

  Map<String, Map<String, dynamic>> _week(String plan, String week) => _fact.putIfAbsent('$plan|$week', () => {});

  Future<http.Response> handle(http.Request req) async {
    await Future<void>.delayed(const Duration(milliseconds: 300)); // a visible «Отправляем…»/loading
    final body = jsonDecode(req.body) as Map<String, dynamic>;
    final args = body['args'] as List? ?? const [];
    final Object? result = switch (body['action']) {
      'bootstrap' => _bootstrap(args.firstOrNull as String?),
      'listPlans' => _plans.keys.toList(),
      'getPlan' => _plans.containsKey(args.first) ? _planJson(args.first as String) : null,
      'getProgress' => _week(args[0] as String, args[1] as String),
      'saveSession' => _save(args.first as Map<String, dynamic>, cardio: false),
      'saveCardio' => _save(args.first as Map<String, dynamic>, cardio: true),
      'getPrefs' => const {},
      'setPrefs' => {'ok': true},
      _ => null,
    };
    if (result == null) return _json({'ok': false, 'code': 'bad_action', 'error': 'unknown action'});
    return _json({'ok': true, 'result': result});
  }

  Map<String, dynamic> _bootstrap(String? name) {
    final plan = _plans.containsKey(name) ? name! : _plans.keys.first;
    final weeks = _plans[plan]!.$1;
    return {'plans': _plans.keys.toList(), 'prefs': const {}, 'plan': _planJson(plan), 'progress': _week(plan, weeks.last)};
  }

  /// Same session_id again → duplicate (R-FIN-4); otherwise the payload becomes the day's fact.
  Map<String, dynamic> _save(Map<String, dynamic> p, {required bool cardio}) {
    final sid = '${p['session_id'] ?? ''}';
    if (sid.isEmpty) return {'ok': false, 'code': 'no_session_id', 'error': 'no session_id'};
    if (!_seen.add(sid)) return {'ok': true, 'written': 0, 'duplicate': true};
    final base = {'session_id': sid, 'date': p['date'], 'feel': p['feel'], 'status': 'completed'};
    final sets = p['sets'] as List? ?? const [];
    _week('${p['plan']}', '${p['week']}')['${p['day']}'] = cardio
        ? {...base, 'cardio': true, 'sets': [], for (final k in ['type', 'duration', 'hr', 'rpe', 'note']) k: p[k]}
        : {
            ...base,
            'sets': [
              for (final s in sets) {...s as Map<String, dynamic>, 'exercise': s['name'], 'is_warmup': s['is_warmup'] == true ? 'yes' : ''},
            ],
          };
    return {'ok': true, 'written': cardio ? 1 : sets.length};
  }

  static http.Response _json(Object o) =>
      http.Response(jsonEncode(o), 200, headers: {'content-type': 'application/json; charset=utf-8'});
}
