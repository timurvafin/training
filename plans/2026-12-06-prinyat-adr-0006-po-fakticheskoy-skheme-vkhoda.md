# Принять ADR-0006 по фактической схеме входа

## Цель

ADR-0006 «Авторизация нативного клиента» описывает схему входа как черновик спайка. Схема уже работает на iPhone с 2026-12-06. Записать в ADR фактическую схему, убрать устаревшее и перевести ADR в статус «Принято». Поправить раздел «Настройка API» в `mobile/README.md`: там ещё OAuth consent External/Testing и 7-дневный отзыв входа.

## Предпосылки

- Трекер: Fizzy #366
- Источники фактов: `PRIVATE.md` (раздел «HTML-трекер», вне репо), заметки фазы 3 плана `plans/2026-09-27-trenirovki-na-flutter-ios-ot-dizayna-do-ustanovki.md`, код `app/server.ts`, `app/appsscript.json`, `mobile/lib/data/auth.dart`, `mobile/lib/data/api.dart`.
- Факты: скрипт привязан к стандартному GCP-проекту (с 2026-12-05); consent Internal; iOS OAuth-клиент; Google Sign-In во Flutter со scopes `spreadsheets`, `drive`, `userinfo.email`; `POST /exec` с `Authorization: Bearer`, 302 на `script.googleusercontent.com` и GET туда; без токена 401; `doPost` проверяет владельца таблицы (`forbidden`); деплой `access: MYSELF`, `executeAs: USER_ACCESSING`.
- Репо публичный. ID GCP-проекта, client ID, scriptId, deploymentId, URL `/exec`, аккаунты — только в `PRIVATE.md`.
- В репо параллельно работает другой агент (`mobile/lib`, `mobile/test`, `app/SPEC.md`). Коммит берёт только файлы этой задачи.

## Решения

- **Internal, а не External/Testing** — аккаунт владельца в Google Workspace, Internal доступен и не требует верификации. В статусе Testing Google отзывает вход раз в 7 дней. Допущение: обоснование записываю по этим двум фактам, без отдельной проверки в консоли.
- **Результаты спайка с токеном clasp оставить кратко** — они объясняют, почему нужен свой OAuth-клиент со scopes скрипта.

---

## Фаза 1: ADR-0006

> ADR описывает рабочую схему и имеет статус «Принято».

- [x] Переписать `app/docs/adr/0006-native-api-auth.md`: статус «Принято» с датой, разделы «Контекст», «Решение» (GCP, consent, iOS-клиент, scopes, запрос, защита), «Почему Internal», «Последствия», без раздела «Открыто».
- [x] Проверить, что ADR не содержит ID и URL из `PRIVATE.md`.

**Ресурсы:** `app/docs/adr/0006-native-api-auth.md`, `mobile/lib/data/auth.dart`, `mobile/lib/data/api.dart`, `app/server.ts`

## Фаза 2: README и коммит

> Инструкция настройки совпадает с фактической схемой, изменения в коммите.

- [x] Поправить раздел «Настройка API» в `mobile/README.md`: привязка стандартного GCP-проекта, consent Internal без 7-дневного отзыва.
> Заметка 2026-12-06: `grep "7 дней"` из критериев находит строку 17 README про 7-дневную подпись Personal Team Apple — она не про OAuth и остаётся.
- [x] Проверить `git diff --cached` и grep по маркерам ID — пусто.
- [x] Закоммитить план, ADR и README одной командой `git add <пути> && git commit`.

**Ресурсы:** `mobile/README.md`

---

## Что не делаем

- Не меняем код клиента и сервера.
- Не пушим.
- Не закрываем карточку #366.

## Критерии успеха

- [ ] ADR-0006 в статусе «Принято» — **Метод:** `grep -n "Статус: принято" app/docs/adr/0006-native-api-auth.md`
- [ ] README не упоминает External/Testing и 7-дневный отзыв — **Метод:** `grep -nE "External|Testing|7 дней" mobile/README.md` пусто
- [ ] В коммите нет ID и URL — **Метод:** добавленные строки `git show HEAD` не содержат ID и URL из `PRIVATE.md` (grep по их фрагментам) — пусто; **Не должно:** в коммит попали чужие файлы — **Метод:** `git show --stat HEAD` показывает только план, ADR и README
