// D-GUARD, D-REMOVE-SET, D-RESTART as CupertinoActionSheet (screens.md «HIG vs», item 6).

import 'package:flutter/cupertino.dart';

import '../app/controller.dart';

/// Texts: title, message, verb, destructive.
(String, String, String, bool) confirmTexts(Confirm kind) => switch (kind) {
      Confirm.discardDraft => (
          'Прогресс этого дня будет потерян',
          'Отмеченные подходы ещё не отправлены в таблицу.',
          'Сбросить прогресс',
          true,
        ),
      Confirm.removeSet => ('Удалить заполненный подход?', 'В нём уже есть отметка или повторы.', 'Удалить подход', true),
      Confirm.restart => (
          'Начать тренировку заново?',
          'Отправленная запись останется в таблице, актуальной станет новая.',
          'Начать заново',
          false,
        ),
    };

/// The controller is built before the tree, so the sheet finds its context through [navigator].
Confirmer confirmer(GlobalKey<NavigatorState> navigator) => (kind) async {
      final context = navigator.currentContext;
      if (context == null) return false;
      final (title, message, verb, destructive) = confirmTexts(kind);
      final ok = await showCupertinoModalPopup<bool>(
        context: context,
        builder: (c) => CupertinoActionSheet(
          title: Text(title),
          message: Text(message),
          actions: [
            CupertinoActionSheetAction(
              isDestructiveAction: destructive,
              onPressed: () => Navigator.pop(c, true),
              child: Text(verb),
            ),
          ],
          cancelButton: CupertinoActionSheetAction(isDefaultAction: true, onPressed: () => Navigator.pop(c, false), child: const Text('Отмена')),
        ),
      );
      return ok ?? false;
    };
