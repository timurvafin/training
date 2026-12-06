# Сделать Live Activity таймера отдыха

## Цель

Между подходами телефон обычно заблокирован. Сейчас приходит только уведомление в конце отдыха (R-TMR-6). Нужен обратный отсчёт отдыха на экране блокировки и в Dynamic Island: Live Activity из нативного Widget Extension (ActivityKit) с `Text(timerInterval:)`, мост из Flutter. Отсчёт идёт без приложения. Уведомление R-TMR-6 остаётся.

## Предпосылки

- Трекер: Fizzy #367
- Источник: UI/UX-аудит 2026-12-06, п. 2.11; SPEC §7 (R-TMR-1…9), §15 «Не делаем» — там строка «Live Activity не делаем», её надо снять.
- Код таймера: `mobile/lib/app/controller.dart` (`_startTimer`, `timerAdjust`, `timerTogglePause`, `timerDismiss`, `_reschedule`, `_resetTimer`), состояние — `mobile/lib/domain/rest.dart` (`RestTimer`: `endsAt`, `pausedLeft`, `total`). Уведомление — `mobile/lib/platform/rest_notifier.dart` за интерфейсом `RestNotifier`.
- iOS-проект: `objectVersion = 54`, плагины через SPM, Runner `IPHONEOS_DEPLOYMENT_TARGET = 15.0`. Team ID уже есть в pbxproj (с коммита scaffold), его можно повторить в target расширения.
- Mac: Xcode 27.2, iPhone 16 Pro Max (iOS 27) в паре. Подписанная сборка — только в GUI-сессии Mac (agterm), по SSH `codesign` падает с errSecInternalComponent.
- Главный риск: подпись бесплатной Personal Team. Не проверено, создаёт ли Xcode provisioning для app extension и пускает ли iOS Live Activity такого приложения. Поэтому фаза 1 — спайк, и при провале работа останавливается.
- Ресёрч по памяти модели (без WebSearch): ActivityKit — iOS 16.1+; App Group для ActivityKit не нужна — данные идут через `ActivityAttributes`/`ContentState`, App Group требует только пакет `live_activities` (картинки, общий UserDefaults). Данные могут устареть — проверяются сборкой.

## Решения

- **Свой platform channel, без пакета `live_activities`** — пакету нужна App Group, у Personal Team её, вероятно, нет. Канал маленький: `start/update/end`, всё состояние — в аргументах.
- **Target расширения добавляет скрипт на гем `xcodeproj`** (из CocoaPods на Mac), а не ручная правка pbxproj — меньше риска сломать проект. Скрипт разовый, в репо не кладём; результат — diff pbxproj.
- **Общий файл атрибутов** `RestActivityAttributes.swift` входит в оба target (Runner и расширение) — тип должен совпасть.
- **Расширение: iOS 16.1+**, Runner остаётся на 15.0, вызовы ActivityKit под `#available(iOS 16.1, *)`.
- **Пауза** — `Text(timerInterval:pauseTime:)` и `ProgressView(timerInterval:)` с паузой; **переотдых** — `staleDate = endsAt`: после конца система перерисует вид с `isStale`, вид покажет «Отдых окончен» и счёт вверх (`Text(endsAt, style: .timer)`). Так переход через ноль не требует приложения.
- **Мост за интерфейсом `RestActivity`** рядом с `RestNotifier`: контроллер вызывает его в тех же точках, что `_reschedule`/`_resetTimer`. В тестах — фейк.
- **Тумблер ⚙ «Сигнал» Live Activity не выключает** — это не сигнал, а отображение (допущение).
- **Live Activity закрывается** по «Пропустить»/«Готово», сбросу (R-TMR-5: смена дня/недели/плана, завершение, «Начать заново»). При запуске приложения без восстановленного таймера — закрываются все оставшиеся. Если приложение не вернулось — Live Activity висит до системного лимита (допущение, приемлемо: следующий ✓ её заменит).
- **Тап по Live Activity** открывает приложение (поведение по умолчанию); переход на день черновика уже даёт R-START-7.

---

## Фаза 1: Спайк подписи с Personal Team

> Минимальный Widget Extension с Live Activity собирается и подписывается Personal Team; при провале — стоп.

- [x] Написать минимальный `RestActivityAttributes.swift`, виджет расширения с `ActivityConfiguration` и `Text(timerInterval:)`, `Info.plist` расширения.
- [x] Добавить target `RestTimerWidget` в `Runner.xcodeproj` скриптом `xcodeproj` на Mac: app-extension, iOS 16.1, embed в Runner, тот же team, bundle id `ru.timurv.trainingTracker.RestTimerWidget`.
- [x] Добавить в `Runner/Info.plist` ключ `NSSupportsLiveActivities = YES` и канал `start/end` в `AppDelegate.swift`.
- [x] Собрать без подписи: `mobile/scripts/mac.sh build`.
- [x] Собрать с подписью в GUI-сессии Mac (`xcodebuild … -allowProvisioningUpdates`, затем `flutter build ios --release`), записать результат и ошибки в заметки плана.
- [x] Установить сборку на iPhone через `xcrun devicectl device install app`, если телефон доступен.
- [x] Принять решение: подпись прошла → фаза 2; не прошла → блокер в плане и карточке, откат изменений Xcode-проекта, стоп.

> Итог спайка 2026-12-06: подписанная Personal Team сборка с расширением прошла. `flutter build ios --release` сам включил автоподпись («Automatically signing … development team»), provisioning для `ru.timurv.trainingTracker.RestTimerWidget` создан автоматически, ошибок нет. `codesign -dv` на `.appex`: Authority «Apple Development», entitlements `application-identifier`, `get-task-allow`. App Group не понадобилась. `xcrun devicectl device install app` на iPhone — успешно. Запуск Live Activity на телефоне проверяется вручную после фазы 3 (без Dart-вызова её нечем запустить).
> Отклонение: виды экрана блокировки и Dynamic Island и канал `show/end` написаны сразу в фазе 1 (тот же код, что нужен фазе 2), чтобы не делать вторую подписанную сборку. `end` закрывает все активности, отдельный `endAll` не нужен. Скрипт target — разовый, в scratchpad, в репо не лёг.

**Ресурсы:** `mobile/ios/Runner.xcodeproj/project.pbxproj`, `mobile/ios/Runner/AppDelegate.swift`, `mobile/ios/Runner/Info.plist`, `~/src/personal/training-install.sh` (на Mac)

## Фаза 2: Нативная Live Activity

> Полноценный вид для экрана блокировки и Dynamic Island по HIG, канал `start/update/end`.

- [x] Расширить `ContentState`: упражнение, `endsAt`, `total`, `pausedLeft`; атрибуты — название дня/упражнения.
- [x] Сделать вид экрана блокировки: упражнение, крупный отсчёт, полоса прогресса, состояние паузы, переотдых через `isStale`.
- [x] Сделать Dynamic Island: compact (иконка + отсчёт), minimal (отсчёт), expanded (упражнение, отсчёт, полоса).
- [x] Сделать канал `ru.timurv.trainingTracker/rest_activity` в `AppDelegate.swift`: `start` (заменяет текущую), `update`, `end`, `endAll`; без iOS 16.1 и при выключенных Live Activities — тихо ничего.
- [x] Проверить сборку без подписи: `mobile/scripts/mac.sh build`.

> Заметка: код фазы написан в фазе 1. `ContentState` = упражнение, `start`/`end` интервала, `pausedAt`; атрибуты пустые — всё меняется по ходу. `mac.sh build` зелёный.

**Ресурсы:** `mobile/ios/RestTimerWidget/`, `mobile/ios/Runner/RestActivityAttributes.swift`, HIG live-activities

## Фаза 3: Dart-мост и контроллер

> Контроллер ведёт Live Activity в тех же точках, что уведомление.

- [x] Добавить интерфейс `RestActivity` (`show(RestTimer)`, `end()`) и реализацию `ChannelRestActivity` в `mobile/lib/platform/rest_activity.dart`.
- [x] Передать `RestActivity` в `AppController` (необязательный параметр, по умолчанию — пустая реализация) и создать реальную в `main.dart`.
- [x] Вызывать `show` при старте, −15/+15, паузе/продолжении и восстановлении черновика; `end` — в `_resetTimer` и при отмене восстановления; `endAll` при запуске без таймера.
- [x] Написать smoke-тест контроллера с фейком `RestActivity`: старт → show, +15 → show с новым `endsAt`, «Пропустить» → end.
- [x] Прогнать `mobile/scripts/mac.sh test` и `mobile/scripts/mac.sh analyze`.

> Заметка: интерфейс `RestActivity` и `NoRestActivity` лежат в `controller.dart` рядом с `RestNotifier`. `show` идёт из `_reschedule` (старт, ±15, пауза, ⚙) и восстановления, `end` — из `_resetTimer` и при запуске без таймера. Вызовы канала идут строго по очереди. Тесты: 164 зелёных, analyze без замечаний.

**Ресурсы:** `mobile/lib/app/controller.dart`, `mobile/lib/main.dart`, `mobile/test/`

## Фаза 4: SPEC, README, сборка

> Поведение описано в SPEC, подписанная сборка проходит.

- [x] Дополнить SPEC: правило R-TMR-10 (Live Activity) рядом с R-TMR-6, убрать строку «Live Activity не делаем» из §15.
- [x] Дописать в `mobile/README.md` про расширение `RestTimerWidget` и Personal Team.
- [x] Собрать с подписью в GUI-сессии Mac и установить на iPhone, если телефон доступен.
- [x] Закоммитить конкретные пути, проверить `git diff --cached` на ID и секреты.

> Заметка: подписанная релизная сборка с полным кодом прошла в GUI-сессии Mac и установлена на iPhone (`devicectl`, rc=0). Live Activity на телефоне глазами не проверена — нужен ручной прогон (критерии успеха 5–6).

**Ресурсы:** `app/SPEC.md`, `mobile/README.md`

---

## Что не делаем

- Пакет `live_activities`, App Group, push-обновления Live Activity (APNs) — нужен платный аккаунт или не нужно.
- Кнопки в Live Activity (+15/«Пропустить» через App Intents) — отдельная задача, если понадобится.
- Time Sensitive уведомление и прочее, что требует платного Apple Developer.
- Live Activity кардио-дня.

## Критерии успеха

- [ ] Подписанная Personal Team сборка с расширением проходит, provisioning расширения создаётся автоматически — **Метод:** лог `xcodebuild -allowProvisioningUpdates` в GUI-сессии Mac, `codesign -dv` на `.appex`; **Не должно:** ошибок provisioning/entitlements — **Метод:** grep `error:` в логе сборки
- [ ] Сборка без подписи, тесты и analyze зелёные — **Метод:** `mobile/scripts/mac.sh build`, `mobile/scripts/mac.sh test`, `mobile/scripts/mac.sh analyze`
- [ ] Контроллер вызывает мост при старте, +15 и «Пропустить» — **Метод:** smoke-тест в `mobile/test/`
- [ ] SPEC описывает Live Activity — **Метод:** `grep -n "R-TMR-10" app/SPEC.md`; **Не должно:** строки «Live Activity для таймера не делаем» — **Метод:** `grep -c "Live Activity для таймера не делаем" app/SPEC.md` = 0
- [ ] На iPhone после ✓ подхода на экране блокировки и в Dynamic Island идёт обратный отсчёт; +15 и пауза его меняют; «Пропустить» убирает — **Метод:** пользователь глазами на iPhone
- [ ] После нуля Live Activity показывает «Отдых окончен» и счёт вверх, уведомление R-TMR-6 приходит как раньше — **Метод:** пользователь глазами на iPhone с заблокированным экраном
- [ ] В репо нет EXEC_URL, OAuth client ID и прочих секретов — **Метод:** `git log -p` новых коммитов, grep `script.google.com/macros/s/` и `apps.googleusercontent.com`
