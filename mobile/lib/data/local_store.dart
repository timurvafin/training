// On-device prefs and the single draft (ADR-0005, SPEC §12).

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/rest.dart';
import '../domain/session.dart';

typedef Draft = ({Session session, RestTimer? timer});

class LocalStore {
  LocalStore(this._p);
  final SharedPreferences _p;

  static Future<LocalStore> open() async => LocalStore(await SharedPreferences.getInstance());

  static const _draftKey = 'draft';

  // R-DRAFT-6: prefs are local only.
  String? get planName => _p.getString('plan_name');
  String? get lastWeek => _p.getString('last_week');
  String? get lastDay => _p.getString('last_day');
  bool get muted => _p.getBool('muted') ?? false;

  Future<void> setPlanName(String v) => _p.setString('plan_name', v);
  Future<void> setLastWeek(String v) => _p.setString('last_week', v);
  Future<void> setLastDay(String v) => _p.setString('last_day', v);
  Future<void> setMuted(bool v) => _p.setBool('muted', v);

  /// R-DRAFT-1: the draft with its rest timer (R-DRAFT-4); null when absent or unreadable.
  Draft? get draft {
    final raw = _p.getString(_draftKey);
    if (raw == null) return null;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      final t = j['timer'];
      return (session: Session.fromJson(j), timer: t == null ? null : RestTimer.fromJson(t as Map<String, dynamic>));
    } catch (_) {
      return null; // ponytail: a corrupt draft is dropped silently; surface it if it ever happens
    }
  }

  /// R-DRAFT-2: called after every edit; callers ignore the result's errors.
  Future<void> saveDraft(Session session, {RestTimer? timer}) =>
      _p.setString(_draftKey, jsonEncode({...session.toJson(), 'timer': timer?.toJson()}));

  /// R-DRAFT-3.
  Future<void> clearDraft() => _p.remove(_draftKey);
}
