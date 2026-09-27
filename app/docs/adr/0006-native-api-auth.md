# ADR-0006: Авторизация нативного клиента в Apps Script JSON-API

Дата: 2026-09-27 · Статус: черновик (спайк не завершён)

## Контекст
Flutter-клиент вызывает `doPost` веб-приложения (`/exec`, деплой «Только я», `executeAs: USER_ACCESSING`) по HTTP.
Нужен OAuth Bearer-токен владельца с достаточными scopes.

## Результаты спайка
- Без токена: `POST /exec` → **401**. Анонимный доступ закрыт.
- Токен clasp (scopes: `drive.file`, `drive.metadata.readonly`, `script.*`, `cloud-platform`, `userinfo.email`): не 401, но вместо JSON — HTML-страница «нужна авторизация».
  Вывод: токен опознан, но его scopes не покрывают scopes скрипта (`spreadsheets`) и/или нужный для веб-приложения `drive`.
- Дополнительная защита: `doPost` пропускает только владельца таблицы (`Session.getEffectiveUser()` = `getOwner()`), иначе `forbidden`.

## Открыто
- Проверить токен со scopes `spreadsheets` + `drive` (+ `userinfo.email`): `clasp login --user spike --extra-scopes …` (нужен вход пользователя в браузере).
- OAuth-клиент для iOS (Google Sign-In): создать в GCP-проекте скрипта клиента типа iOS с bundle id `ru.timurv.trainingTracker`; запросить те же scopes.

## Решение (предварительно)
Клиент: Google Sign-In на iOS → access token со scopes скрипта → `POST /exec` с `Authorization: Bearer`, следовать 302 (GET на `script.googleusercontent.com`). Ответ-HTML вместо JSON = «нужен вход/согласие» → экран «Войти в Google».
