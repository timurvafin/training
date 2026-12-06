# ADR-0006: Авторизация нативного клиента в Apps Script JSON-API

Дата: 2026-09-27 · Статус: принято 2026-12-06 (работает на iPhone)

## Контекст
Flutter-клиент вызывает `doPost` веб-приложения Apps Script (`/exec`) по HTTP.
Деплой — «Только я»: `access: MYSELF`, `executeAs: USER_ACCESSING` (`app/appsscript.json`).
Workspace блокирует анонимный доступ, поэтому клиенту нужен OAuth Bearer-токен владельца со scopes скрипта.

Спайк 2026-09-27 показал:
- без токена `POST /exec` → **401**;
- токен clasp (scopes `drive.file`, `script.*`, `cloud-platform` и др.) не даёт 401, но вместо JSON приходит HTML «нужна авторизация»: его scopes не покрывают `spreadsheets` и `drive`.

Вывод: нужен свой OAuth-клиент приложения, который запрашивает scopes скрипта.

## Решение
1. **GCP-проект.** Скрипт привязан к стандартному GCP-проекту (Apps Script → Project Settings → GCP project). У проекта «по умолчанию» консоль недоступна, OAuth-клиента в нём не создать.
2. **OAuth consent screen** — тип **Internal**, scopes:
   - `https://www.googleapis.com/auth/spreadsheets`
   - `https://www.googleapis.com/auth/drive`
   - `https://www.googleapis.com/auth/userinfo.email`
3. **OAuth-клиент типа iOS** в том же GCP-проекте, bundle id приложения. Client ID и URL scheme — в `ios/Flutter/Secrets.xcconfig` (вне git), настройка — `mobile/README.md`.
4. **Клиент** (`mobile/lib/data/auth.dart`): Google Sign-In (`google_sign_in`) → access token с этими scopes. Сначала тихий вход; если нужен вход или согласие — экран «Войти в Google».
5. **Запрос** (`mobile/lib/data/api.dart`): `POST /exec` с `Authorization: Bearer <token>`, без автоперехода по редиректу. Apps Script отвечает 302 на `script.googleusercontent.com`, тело ответа клиент забирает GET-запросом туда.
6. **Ответы, которые означают «нужен вход»**: HTTP 401 или HTML вместо JSON (страница входа или согласия).
7. **Проверка владельца** (`app/server.ts`, `isOwner`): `doPost` сверяет `Session.getEffectiveUser()` с владельцем таблицы, иначе `{ok: false, code: 'forbidden'}`. Это вторая линия защиты поверх деплоя «Только я».

ID GCP-проекта, client ID, scriptId, deploymentId и URL `/exec` в репо не пишем: репо публичный, значения хранятся в `PRIVATE.md`.

## Почему Internal, а не External/Testing
- Аккаунт владельца — Google Workspace. Тип Internal доступен пользователям организации и не требует верификации приложения Google.
- В варианте External со статусом Testing Google отзывает вход раз в 7 дней. Приложение просило бы войти заново каждую неделю.
- Публикация External в Production требует верификации из-за scope `drive`. Для одного пользователя это лишняя работа.

## Последствия
- Вход в приложение работает только для аккаунтов организации владельца. Для личного трекера одного человека это подходит.
- Новый scope в скрипте → добавить его в consent screen и в `googleScopes` клиента, иначе вместо JSON придёт HTML и клиент покажет «Войти в Google».
- Перенос скрипта в другой GCP-проект требует нового iOS OAuth-клиента и новых значений в `Secrets.xcconfig`.
