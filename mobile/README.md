# Тренировки — iOS-приложение

iOS-клиент трекера тренировок (Flutter). Поведение — [`app/SPEC.md`](../app/SPEC.md), API — [`app/DATA-CONTRACT.md`](../app/DATA-CONTRACT.md) («HTTP JSON-API (doPost)»).

```sh
flutter test && flutter analyze
flutter build ios --no-codesign --debug   # собирается и без настройки API
```

Из Linux-контейнера agent-sandbox — `scripts/mac.sh test|analyze|build|run`: rsync `mobile/` на Mac в `~/src/personal/training-app` через мост `hostctl` и запуск там. Файлы из `.gitignore` (кэши сборки, `Secrets.xcconfig`) скрипт не передаёт и не удаляет.

> CocoaPods: на этом Mac старый `/usr/local/bin/pod` 1.10 перекрывает brew-овский — запускать сборки с `PATH=/opt/homebrew/bin:$PATH`.

## Установка на iPhone

1. iPhone: Настройки → Конфиденциальность и безопасность → **Режим разработчика** → вкл (перезагрузка), подключить кабелем, «Доверять этому компьютеру».
2. `open ios/Runner.xcworkspace` → Runner → Signing & Capabilities → Team: свой Apple ID (Personal Team подходит; с ней подпись живёт 7 дней — потом переустановить).
3. Сборка и установка релизной версии:
   ```sh
   flutter run --release -d <iphone id> --dart-define=EXEC_URL=… --dart-define=GIT_SHA=$(git rev-parse --short HEAD)
   ```
   `flutter devices` — id телефона. Первый запуск: на iPhone Настройки → Основные → VPN и управление устройством → доверять разработчику.
4. Уведомления: разрешить при первом таймере. Time Sensitive требует платного Apple Developer (capability в Xcode), без неё уведомление приходит как обычное.
5. Live Activity таймера отдыха (R-TMR-10) — расширение `ios/RestTimerWidget` (WidgetKit, iOS 16.2+), канал `ru.timurv.trainingTracker/rest_activity` (`ios/Runner/RestActivityPlugin.swift` ↔ `lib/platform/rest_activity.dart`). App Group не нужна: всё состояние идёт в аргументах вызова. С Personal Team расширение подписывается автоматически (provisioning создаётся при сборке). Сборка с подписью — только в GUI-сессии Mac: по SSH `codesign` падает с errSecInternalComponent.

## Настройка API

Репозиторий публичный: URL веб-приложения и OAuth client ID в git не попадают. Авторизация — [ADR-0006](../app/docs/adr/0006-native-api-auth.md).

1. **GCP.** Скрипт привязан к стандартному GCP-проекту (Apps Script → Project Settings → GCP project → Change project). У проекта «по умолчанию» консоль недоступна, OAuth-клиента в нём не создать. ID проекта хранится в `PRIVATE.md`.
   - OAuth consent screen: тип **Internal** (аккаунт Google Workspace), без Test users и без 7-дневного отзыва входа;
     scopes `…/auth/spreadsheets`, `…/auth/drive`, `…/auth/userinfo.email`.
     Почему Internal — ADR-0006.
   - Credentials → Create OAuth client ID → тип **iOS**, bundle id `ru.timurv.trainingTracker`.
     Из результата нужны **Client ID** (`123-abc.apps.googleusercontent.com`) и **iOS URL scheme** (`com.googleusercontent.apps.123-abc`).
2. **`ios/Flutter/Secrets.xcconfig`** (в `.gitignore`, подключается из `Debug.xcconfig`/`Release.xcconfig` через `#include?`) —
   Xcode подставляет значения в `Info.plist` (`GIDClientID`, URL scheme для возврата из окна входа):
   ```
   GOOGLE_IOS_CLIENT_ID = 123-abc.apps.googleusercontent.com
   GOOGLE_REVERSED_CLIENT_ID = com.googleusercontent.apps.123-abc
   ```
3. **`--dart-define`** при `flutter run`/`build`:
   - `EXEC_URL` — URL веб-приложения `https://script.google.com/macros/s/…/exec` (обязательно; хранится в `PRIVATE.md`);
   - `GOOGLE_IOS_CLIENT_ID` — необязательно, перекрывает `GIDClientID` из `Info.plist`.

   ```sh
   flutter run --dart-define=EXEC_URL=https://script.google.com/macros/s/…/exec
   ```

   URL scheme (`GOOGLE_REVERSED_CLIENT_ID`) через `--dart-define` не передать: iOS читает его из `Info.plist` при установке, поэтому он только в `Secrets.xcconfig`.

## Демо-режим

`--dart-define=DEMO=1` — вместо Apps Script и входа в Google in-memory бэкенд [`lib/data/demo_backend.dart`](lib/data/demo_backend.dart) (`http.MockClient` отвечает на doPost по DATA-CONTRACT) с планом прототипа: `fullbody` (недели 1–4, дни 1–3 + «Кардио 1», разминки, отдых, заметки) и `Восстановление`. Недели 1–2 выполнены, в «Неделе 3» (открывается на чистом устройстве) — «День 1». Отправки пишутся в память (повтор `session_id` → `duplicate`) и живут до перезапуска. `EXEC_URL` и `Secrets.xcconfig` не нужны.

```sh
flutter run -d <simulator id> --dart-define=DEMO=1
```

Integration-тест (демо-бэкенд через `buildApp(demo: true)`, без define):

```sh
xcrun simctl list devices available | grep iPhone    # id симулятора
xcrun simctl boot <id> && open -a Simulator
flutter test integration_test -d <id>
```

Скриншоты ключевых экранов (`docs/design/screenshots-app/`): `integration_test/screenshots.dart` проходит экраны и печатает `SHOT:<имя>`, хост на каждый маркер делает `xcrun simctl io <id> screenshot`. Тёмная тема и крупный шрифт — `xcrun simctl ui <id> appearance dark` / `content_size accessibility-extra-large` перед запуском, префикс имён — `--dart-define=SHOT_PREFIX=dark-`.

```sh
flutter test integration_test/screenshots.dart -d <id> 2>&1 | while IFS= read -r l; do
  case "$l" in *SHOT:*) sleep 1; xcrun simctl io <id> screenshot "docs/design/screenshots-app/${l##*SHOT:}.png";; esac
done
```
