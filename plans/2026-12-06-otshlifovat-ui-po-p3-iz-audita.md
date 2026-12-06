# Отшлифовать UI по P3 из аудита

## Цель

Закрыть пункты P3 аудита UI 2026-12-06 (п. 2.12–2.15 и §3) в приложении `mobile/`: шит закрывается протяжкой за тело, «Повторить» на экране ошибки внизу, read-only день без колонки ✓, строка «Нет сети — черновик сохраняется» до «Завершить», контурный ⚙, чип «+ разм. ✓», непрозрачная шапка при настройке доступности. Каждое изменение поведения записано в `app/SPEC.md`, тесты зелёные, analyze без замечаний.

## Предпосылки

- Трекер: Fizzy #368
- Источник требований — описание карточки #368 и аудит `ui-ux-proposals.md` (scratchpad сессии, разделы 2.12–2.15 и §3).
- Последние коммиты UI: 3d20908 (шапка вариант C, focusSet, бар над клавиатурой), e875a73 (VoiceOver у ✓). Базовый прогон `mac.sh test` до правок — 159 тестов зелёные.
- Flutter 3.47.5 на Mac. `AccessibilityFeatures` не отдаёт Reduce Transparency: есть `highContrast` («Увеличить контраст» в iOS), `reduceMotion`, `boldText` и др. Флага прозрачности нет.
- pub.dev с Mac сейчас отвечает (HTTP 200), поэтому `connectivity_plus` можно поставить.
- Шит — свой `SheetFrame` поверх `showCupertinoModalPopup` (`sheets/sheet.dart`); жест закрытия висит только на грабере и строке навигации. `showCupertinoSheet` не берём: у него нет detent «medium».
- Сборка и тесты — только на Mac через `mobile/scripts/mac.sh test|analyze` (rsync + hostctl). На iPhone не ставим.
- Делегация исследования не нужна: код прочитан напрямую (sheet, full_screen, error_screen, day_screen, exercise_card, set_row, sync_line, controller).

## Решения

- **Reduce Transparency → `MediaQuery.highContrastOf`.** Flutter не даёт флаг Reduce Transparency. Ближайший доступный — «Увеличить контраст»: при нём шапка после прокрутки — непрозрачный `surfaceElevated` без блюра. Сам Reduce Transparency записываем как неосуществимый без нативного канала.
- **Протяжка за тело шита.** Тело получает физику `AlwaysScrollable(Clamping)`. Overscroll вниз у начала тела копится в тот же `_drag`, что и жест грабера. Конец жеста решает те же пороги (80 pt / 700 pt/s). Флик вниз посреди прокрученного тела шит не закрывает.
- **Офлайн-строка.** `connectivity_plus` → поток `bool` (есть сеть) в конструкторе `AppController` (как `haptics`/`notifier`, тесты дают свой поток). Строка — новый `SyncKind.offlineDraft`, без «Повторить», вторичным цветом. Приоритет: ниже сообщений R-SYNC-4, выше подсказки кардио. Показывается в редактируемом дне.
- **Чип разминки.** Суффикс «+ разм. ✓», когда у упражнения есть разминки, все они отмечены и не все рабочие выполнены.
- **⚙ контурный.** `CupertinoIcons.gear_alt` (SF `gearshape`). Правило иконок в `tokens.md` §8 уточняем: кнопки панели — контурные (HIG).

---

## Фаза 1: Шит и экран ошибки

> Шит закрывается протяжкой за тело (2.12), «Повторить» закреплена внизу экрана ошибки (2.13).

- [x] Передать overscroll тела `SheetFrame` в жест закрытия в `mobile/lib/ui/sheets/sheet.dart`
- [x] Добавить в `FullScreen` закреплённый `footer` над safe area в `mobile/lib/ui/screens/full_screen.dart`
- [x] Перенести «Повторить» экрана ошибки в `footer` в `mobile/lib/ui/screens/error_screen.dart`
- [x] Добавить smoke-тест: протяжка за тело закрывает шит завершения (`mobile/test/ui/sheets_test.dart`)
- [x] Записать правила в `app/SPEC.md` (R-FIN-2, R-SET-UI-1, R-START-5)

**Ресурсы:** `mobile/lib/ui/sheets/sheet.dart`, `mobile/lib/ui/screens/`, `mobile/test/ui/sheets_test.dart`, `mobile/test/ui/screens_test.dart`

## Фаза 2: Карточка упражнения и шапка

> Read-only без колонки ✓ (2.14), чип «+ разм. ✓», контурный ⚙, непрозрачная шапка при «Увеличить контраст».

- [x] Убрать колонку ✓ из read-only строк и заголовка колонок в `set_row.dart` и `exercise_card.dart`
- [x] Пересчитать ширину колонок без ✓ в `needsWrap` (`exercise_card.dart`)
- [x] Добавить суффикс «+ разм. ✓» в чип счётчика и в его подпись VoiceOver
- [x] Заменить ⚙ на `CupertinoIcons.gear_alt` в `day_screen.dart` и строку в `mobile/docs/design/tokens.md` §8
- [x] Сделать шапку `_EdgeBar` непрозрачной без блюра при `MediaQuery.highContrastOf` в `day_screen.dart`
- [x] Добавить smoke-тест чипа разминки и read-only без ✓ (`mobile/test/ui/day_screen_test.dart`)
- [x] Записать правила в `app/SPEC.md` (§3, R-SET-2, R-RO-1)

**Ресурсы:** `mobile/lib/ui/widgets/`, `mobile/lib/ui/day_screen.dart`, `mobile/docs/design/tokens.md`

## Фаза 3: Офлайн-строка до «Завершить»

> Строка «Нет сети — черновик сохраняется» по событию `connectivity_plus` (2.15).

- [x] Добавить `connectivity_plus` в `mobile/pubspec.yaml` и обновить `pubspec.lock` через `mac.sh flutter pub get`
- [x] Добавить поток состояния сети в `mobile/lib/platform/network.dart` на `connectivity_plus`
- [x] Принять поток в `AppController`, добавить `SyncKind.offlineDraft` и строку в геттер `sync`
- [x] Показать строку `offlineDraft` в `SyncLineView` иконкой `wifi_slash` вторичным цветом
- [x] Передать реальный поток в `buildApp` (`mobile/lib/main.dart`)
- [x] Добавить smoke-тест: нет сети → строка видна, сеть вернулась → строки нет (`mobile/test/app/controller_test.dart`)
- [x] Записать правило в `app/SPEC.md` (R-SYNC-1)

**Ресурсы:** `mobile/lib/app/controller.dart`, `mobile/lib/ui/widgets/sync_line.dart`, `mobile/lib/main.dart`

## Фаза 4: Проверка, трекер, коммиты

> Прогнать тесты и analyze, завести карточку «Зал», закоммитить, отчитаться в #368.

- [x] Прогнать `mobile/scripts/mac.sh test` и `mobile/scripts/mac.sh analyze`
- [x] Прогнать `mobile/scripts/mac.sh build`, чтобы проверить сборку iOS с новым плагином
- [x] Проверить, что `integration_test/screenshots.dart` и `app_flow_test.dart` компилируются с правками
- [x] Создать карточку «Зал» (цвет плановых значений, рамки полей) в Waiting доски Training app с тегом `training-app`
- [x] Закоммитить правки по фазам, проверив `git diff --cached` на ID и секреты
- [ ] Написать итог комментарием в карточку #368

> Отклонение: `integration_test/app_flow_test.dart` и `screenshots.dart` искали старую подпись «Подход 1 выполнен» (сломано e875a73, не этим планом); заменено на «Отметить подход 1», оба прогона на симуляторе зелёные. Карточка «Зал» — #370.

**Ресурсы:** `mobile/scripts/mac.sh`, `knowledge/agents/issue-tracker.md` хаба

---

## Что не делаем

- Цвет плановых значений в тёмной теме и замену рамок полей на подчёркивание: их сначала проверяет user в зале (отдельная карточка в Waiting).
- Нативный канал для флага Reduce Transparency.
- Автоповтор отправки по событию «сеть вернулась»: R-FIN-8 остаётся по таймеру и возврату на экран.
- Пересъёмку скриншотов `docs/design/screenshots-app/` и установку на iPhone.

## Критерии успеха

- [ ] Все тесты зелёные — **Метод:** `mobile/scripts/mac.sh test` завершается «All tests passed!»
- [ ] Анализатор без замечаний — **Метод:** `mobile/scripts/mac.sh analyze` печатает «No issues found!»
- [ ] Протяжка за тело закрывает шит, флик посреди прокрученного тела не закрывает — **Метод:** smoke-тест в `mobile/test/ui/sheets_test.dart`; глазами на iPhone
- [ ] Строка «Нет сети — черновик сохраняется» появляется без сети и исчезает с сетью — **Метод:** тест в `mobile/test/app/controller_test.dart`; глазами на iPhone в авиарежиме
- [ ] В read-only дне нет иконок ✓ у подходов — **Метод:** тест в `mobile/test/ui/day_screen_test.dart`; **Не должно:** overflow при крупном шрифте — **Метод:** существующие тесты «no overflow»
- [ ] SPEC описывает все изменения поведения — **Метод:** `grep -n 'черновик сохраняется\|за тело\|разм. ✓' app/SPEC.md`
- [ ] Карточка «Зал» в Waiting с тегом `training-app` и ссылкой на #368 — **Метод:** `fizzy card show N`
- [ ] Вид ⚙, чипа, экрана ошибки и шапки при «Увеличить контраст» устраивает user — **Метод:** глазами на iPhone
