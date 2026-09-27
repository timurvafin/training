import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:training_tracker/data/api.dart';
import 'package:training_tracker/data/auth.dart';

import '../domain/fixtures.dart';

const exec = 'https://script.google.com/macros/s/X/exec';

class FakeTokens implements TokenProvider {
  @override
  Future<String> token({bool interactive = false}) async => 'tok';
}

http.Response json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json; charset=utf-8'});

ApiClient api(MockClientHandler h, {Duration timeout = const Duration(seconds: 30)}) =>
    ApiClient(exec, FakeTokens(), client: MockClient(h), timeout: timeout);

void main() {
  test('POST {action,args} with Bearer; ok → result', () async {
    late http.Request sent;
    final r = await api((req) async {
      sent = req;
      return json({'ok': true, 'result': 42});
    }).call('getProgress', ['fullbody', 'Неделя 1']);
    expect(r, 42);
    expect(sent.method, 'POST');
    expect(sent.headers['Authorization'], 'Bearer tok');
    expect(jsonDecode(sent.body), {'action': 'getProgress', 'args': ['fullbody', 'Неделя 1']});
  });

  test('302 is followed with a GET on Location', () async {
    final calls = <String>[];
    final r = await api((req) async {
      calls.add('${req.method} ${req.url.host}');
      if (req.method == 'POST') {
        return http.Response('', 302, headers: {'location': 'https://script.googleusercontent.com/macros/echo?k=1'});
      }
      return json({'ok': true, 'result': 'x'});
    }).call('bootstrap');
    expect(r, 'x');
    expect(calls, ['POST script.google.com', 'GET script.googleusercontent.com']);
  });

  test('router rejection → ApiRejected(code, message)', () async {
    final f = api((_) async => json({'ok': false, 'code': 'forbidden', 'error': 'not owner'})).call('bootstrap');
    await expectLater(f, throwsA(isA<ApiRejected>().having((e) => e.code, 'code', 'forbidden').having((e) => e.message, 'msg', 'not owner')));
  });

  test('save rejection inside result → ApiRejected; duplicate is a success', () async {
    await expectLater(
      api((_) async => json({'ok': true, 'result': {'ok': false, 'code': 'busy', 'error': 'lock'}})).saveSession({}),
      throwsA(isA<ApiRejected>().having((e) => e.code, 'code', 'busy')),
    );
    final r = await api((_) async => json({'ok': true, 'result': {'ok': true, 'written': 0, 'duplicate': true}})).saveCardio({});
    expect(r, (written: 0, duplicate: true));
  });

  test('HTML instead of JSON → ApiAuthRequired', () async {
    final f = api((_) async => http.Response('<!DOCTYPE html><html>Sign in</html>', 200, headers: {'content-type': 'text/html'})).call('bootstrap');
    await expectLater(f, throwsA(isA<ApiAuthRequired>()));
  });

  test('401 → ApiAuthRequired', () async {
    await expectLater(api((_) async => http.Response('', 401)).call('bootstrap'), throwsA(isA<ApiAuthRequired>()));
  });

  test('timeout → ApiOffline', () async {
    final f = api((_) => Completer<http.Response>().future, timeout: const Duration(milliseconds: 10)).call('bootstrap');
    await expectLater(f, throwsA(isA<ApiOffline>()));
  });

  test('SocketException / ClientException → ApiOffline', () async {
    await expectLater(api((_) => throw const SocketException('no route')).call('bootstrap'), throwsA(isA<ApiOffline>()));
    await expectLater(api((_) => throw http.ClientException('reset')).call('bootstrap'), throwsA(isA<ApiOffline>()));
  });

  test('bootstrap: plan, progress week = prefs.last_week if in plan, else last', () async {
    Map<String, Object?> body(String? lastWeek) => {
          'ok': true,
          'result': {
            'plans': ['fullbody', 'Восстановление'],
            'prefs': {'last_week': ?lastWeek},
            'plan': {...planJson, 'plan': 'fullbody'},
            'progress': {'День 1': {'session_id': 's1', 'date': '2026-09-26', 'feel': '7', 'sets': []}},
          },
        };
    final b = await api((_) async => json(body('Неделя 1'))).bootstrap('fullbody');
    expect(b.plans, ['fullbody', 'Восстановление']);
    expect(b.plan.name, 'fullbody');
    expect(b.week, 'Неделя 1');
    expect(b.progress['День 1']!.sessionId, 's1');
    expect((await api((_) async => json(body('Неделя 9'))).bootstrap()).week, 'Неделя 2');
    expect((await api((_) async => json(body(null))).bootstrap()).week, 'Неделя 2');
  });

  test('getProgress parses the fact of the week', () async {
    final p = await api((_) async => json({
          'ok': true,
          'result': {'Кардио 1': {'cardio': true, 'session_id': 'c1', 'date': '2026-09-25', 'type': 'Эллипс', 'duration': '40'}},
        })).getProgress('fullbody', 'Неделя 1');
    expect(p['Кардио 1']!.cardio!.type, 'Эллипс');
  });
}
