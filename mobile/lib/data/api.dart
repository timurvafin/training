// Apps Script JSON-API client (DATA-CONTRACT "HTTP JSON-API (doPost)", ADR-0006).

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../domain/plan.dart';
import '../domain/progress.dart';
import '../domain/session.dart';
import 'auth.dart';

/// Web app `/exec` URL, passed with `--dart-define=EXEC_URL=…` (never committed: the repo is public).
const execUrlFromEnv = String.fromEnvironment('EXEC_URL');

/// Failures the UI maps to R-SYNC-2 messages.
sealed class ApiError implements Exception {}

/// Router or save rejection: `forbidden`, `bad_request`, `bad_action`, `exception`, `busy`, `no_sets`, …
class ApiRejected extends ApiError {
  ApiRejected(this.code, this.message);
  final String code;
  final String message;
  @override
  String toString() => 'ApiRejected($code: $message)';
}

/// No Google sign-in or consent: 401 or an HTML page instead of JSON (ADR-0006).
class ApiAuthRequired extends ApiError {
  @override
  String toString() => 'ApiAuthRequired';
}

/// Network error or the 30 s client timeout (R-FIN-8).
class ApiOffline extends ApiError {
  ApiOffline(this.cause);
  final Object cause;
  @override
  String toString() => 'ApiOffline($cause)';
}

typedef Bootstrap = ({List<String> plans, Plan plan, String week, Map<String, Session> progress});

class ApiClient {
  ApiClient(this.execUrl, this.tokenProvider, {http.Client? client, this.timeout = const Duration(seconds: 30)})
      : _http = client ?? http.Client();

  final String execUrl;
  final TokenProvider tokenProvider;
  final Duration timeout;
  final http.Client _http;

  /// POST `{action, args}`; returns `result` of `{ok: true, result}`.
  Future<Object?> call(String action, [List<Object?> args = const []]) async {
    final token = await silentToken();
    final http.Response res;
    try {
      res = await _post(token, jsonEncode({'action': action, 'args': args})).timeout(timeout);
    } on TimeoutException catch (e) {
      throw ApiOffline(e);
    } on SocketException catch (e) {
      throw ApiOffline(e);
    } on http.ClientException catch (e) {
      throw ApiOffline(e);
    }
    if (res.statusCode == 401) throw ApiAuthRequired();
    if (res.statusCode >= 500) throw ApiRejected('exception', 'HTTP ${res.statusCode}');
    final Object? json;
    try {
      json = jsonDecode(res.body);
    } on FormatException {
      throw ApiAuthRequired(); // HTML consent/login page
    }
    if (json is! Map<String, dynamic>) throw ApiAuthRequired();
    if (json['ok'] != true) throw ApiRejected(jsonStr(json['code']), jsonStr(json['error']));
    return json['result'];
  }

  /// Silent Google token under the same client timeout: a sign-in that hangs without network
  /// ends as [ApiOffline] (R-START-5), not as an endless loading screen.
  Future<String> silentToken() async {
    try {
      return await tokenProvider.token().timeout(timeout);
    } on TimeoutException catch (e) {
      throw ApiOffline(e);
    }
  }

  /// Apps Script answers 302 to script.googleusercontent.com; the body is fetched with a GET there.
  Future<http.Response> _post(String token, String body) async {
    final req = http.Request('POST', Uri.parse(execUrl))
      ..followRedirects = false
      ..headers['Authorization'] = 'Bearer $token'
      ..headers['Content-Type'] = 'application/json'
      ..body = body;
    final res = await http.Response.fromStream(await _http.send(req));
    final location = res.headers['location'];
    if (location != null && res.statusCode >= 300 && res.statusCode < 400) {
      return _http.get(Uri.parse(execUrl).resolve(location));
    }
    return res;
  }

  /// R-START-1: plans + plan + fact in one request. `week` is the one `progress` was read for:
  /// server `prefs.last_week` when it is in the plan, otherwise the last week (DATA-CONTRACT bootstrap).
  Future<Bootstrap> bootstrap([String? planName]) async {
    final r = await call('bootstrap', [?planName]) as Map<String, dynamic>;
    final plans = [for (final p in r['plans'] as List? ?? const []) jsonStr(p)];
    final planJson = r['plan'] as Map<String, dynamic>? ?? const {};
    final name = jsonStr(planJson['plan']).isNotEmpty ? jsonStr(planJson['plan']) : (planName ?? plans.firstOrNull ?? '');
    final plan = Plan.fromJson(planJson, name: name);
    final lastWeek = jsonStr((r['prefs'] as Map?)?['last_week']);
    final week = plan.weeks.contains(lastWeek) ? lastWeek : (plan.weeks.lastOrNull ?? '');
    final progress = parseProgress(r['progress'] as Map<String, dynamic>? ?? const {}, plan: name, week: week);
    return (plans: plans, plan: plan, week: week, progress: progress);
  }

  Future<Plan> getPlan(String planName) async {
    final r = await call('getPlan', [planName]) as Map<String, dynamic>;
    return Plan.fromJson(r, name: jsonStr(r['plan']).isNotEmpty ? jsonStr(r['plan']) : planName);
  }

  Future<Map<String, Session>> getProgress(String plan, String week) async =>
      parseProgress(await call('getProgress', [plan, week]) as Map<String, dynamic>? ?? const {}, plan: plan, week: week);

  /// `duplicate` = already written earlier with this session_id, still a success (R-FIN-4).
  Future<({int written, bool duplicate})> saveSession(Map<String, Object?> payload) => _save('saveSession', payload);

  Future<({int written, bool duplicate})> saveCardio(Map<String, Object?> payload) => _save('saveCardio', payload);

  /// Save rejections arrive inside `result` (`{ok: false, code}`) and are thrown as [ApiRejected] too.
  Future<({int written, bool duplicate})> _save(String action, Map<String, Object?> payload) async {
    final r = await call(action, [payload]) as Map<String, dynamic>;
    if (r['ok'] != true) throw ApiRejected(jsonStr(r['code']), jsonStr(r['error']));
    return (written: jsonInt(r['written']) ?? 0, duplicate: r['duplicate'] == true);
  }
}
