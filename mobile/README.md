# training_tracker

iOS-клиент трекера тренировок (Flutter). Поведение — [`app/SPEC.md`](../app/SPEC.md), API — [`app/DATA-CONTRACT.md`](../app/DATA-CONTRACT.md) («HTTP JSON-API (doPost)»).

```sh
flutter test && flutter analyze
flutter build ios --no-codesign --debug   # собирается и без настройки API
```

## Настройка API

Репозиторий публичный: URL веб-приложения и OAuth client ID в git не попадают. Авторизация — [ADR-0006](../app/docs/adr/0006-native-api-auth.md).

1. **GCP.** В GCP-проекте Apps Script-скрипта (Apps Script → Project Settings → GCP project; у скрипта с проектом «по умолчанию» его консоль недоступна — сначала привязать стандартный GCP-проект):
   - OAuth consent screen: тип External, статус Testing, свой Google-аккаунт — в Test users;
     scopes `…/auth/spreadsheets`, `…/auth/drive`, `…/auth/userinfo.email`.
     В статусе Testing Google отзывает вход раз в 7 дней — приложение попросит войти снова.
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
