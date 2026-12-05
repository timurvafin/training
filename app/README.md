# Бэкенд трекера тренировки (Apps Script + Google Sheets)

> Клиент — iOS-приложение [`mobile/`](../mobile/README.md), ходит в `doPost` JSON-API. HTML-клиента нет.

JSON-API для трекинга тренировки в реальном времени. Отдаёт план дня из
вкладки «План», пишет факт по подходам во вкладку «Сессии» (кардио — в «Кардио»). Хостится самим
Apps Script — отдельный сервер не нужен. Агент (`/plan-next-week`) забирает «Сессии» и планирует дальше.

- **Поведение (спека):** `SPEC.md` (правила R-…), решения — `docs/adr/`
- **Контракт данных:** `DATA-CONTRACT.md` (структура листов и JSON-обмена)
- **Бэкенд:** `server.ts` (TypeScript) — `doPost` (JSON-роутер), `bootstrap`, `getPlan`, `listPlans`, `getPrefs`/`setPrefs`, `getProgress`, `saveSession`/`saveCardio`
  (общий идемпотентный `saveRowsIdempotent`, с валидацией). Типы Apps Script — через `@types/google-apps-script`.
  Чистая логика — `logic.ts`. Серверные `.gs` для Apps Script **генерируются** из `.ts` (см. ниже).

`logic.ts` — **единый типизированный источник** правил (ESM):
Node-тесты импортируют его напрямую (Node strip-types). Серверные `logic.gs`/`server.gs` для Apps Script
**генерируются** из `logic.ts`/`server.ts` скриптом `gen-gs.mjs` (esbuild снимает типы, `import`/`export`
убираются → top-level глобальные функции). `.gs` — генерируемые артефакты (в `.gitignore`), править их руками нельзя.

## Деплой

Через [`clasp`](https://github.com/google/clasp). Скрипт привязан к Google-таблице (bound script):
`SPREADSHEET_ID` в `deploy.sh` — точка привязки. Для другой таблицы поменяй эту переменную.

### Что нужно от таблицы

В таблице с этим `SPREADSHEET_ID` должны быть:

- хотя бы одна вкладка `План: <название>` (напр. `План: fullbody`);
- лист `Сессии` (16 колонок, 16-я — `exercise_id`) и лист `Кардио` (12 колонок, 12-я — «Самочувствие») с заголовками по `DATA-CONTRACT.md`.

### Разовая настройка

1. `npx @google/clasp login` — авторизоваться в clasp.
2. Включить Apps Script API: https://script.google.com/home/usersettings.

### Сборка и пуш

```bash
cd projects/training/app
./deploy.sh
```

`deploy.sh`: `npm install` → тесты (`npm test`) → **типчек** (`tsc --noEmit`
по `logic.ts`/`server.ts`) → генерирует серверные `logic.gs`+`server.gs` из `.ts` (`gen-gs.mjs`) →
`clasp push` (`server.gs`, `logic.gs`, `appsscript.json`) → обновляет существующее боевое развёртывание (URL `/exec` не меняется).

**Первый запуск** (когда `.clasp.json` ещё нет): `deploy.sh` сам создаёт привязанный к таблице скрипт
(`clasp create-script --parentId $SPREADSHEET_ID`) и делает **первое** развёртывание, печатая URL `/exec`.
После этого один раз открой выданный `/exec` URL **на десктопе** и пройди OAuth-авторизацию (скрипт
запрашивает доступ к таблице) — на телефоне форму согласия проходить неудобно.

Доступ веб-приложения — **«Только я»** (`appsscript.json`: `access: MYSELF`), запуск **от лица открывающего**
(`executeAs: USER_ACCESSING`). Анонимный доступ закрыт.

Серверные `logic.gs`/`server.gs` тоже **генерируются** (из `logic.ts`/`server.ts`) и лежат в `.gitignore`.

## Доступ

Защита — только настройка доступа веб-приложения «Только я» (`access: MYSELF`). Секрета записи нет
(`docs/adr/0003-drop-shared-secret.md`). Деплой с доступом «Все» — небезопасен: писать сможет кто угодно.

## Использование

Клиент и его поведение — [`mobile/README.md`](../mobile/README.md) и [`SPEC.md`](SPEC.md).

## Тесты

```bash
cd projects/training/app
npm install
npm test          # node --test tests/*.test.js + vitest run tests/server.test.ts
npm run typecheck # tsc --noEmit по logic.ts/server.ts (strict, @types/google-apps-script)
npm run gen:gs    # logic.gs/server.gs из .ts
```

- `tests/logic.test.js` — чистая логика `logic.ts` на встроенном раннере Node (импорт `.ts` напрямую, Node strip-types):
  парсинг плана (вкл. колонку «Отдых»), валидация payload, идемпотентность (`findDuplicate`), сборка строк «Сессии»/«Кардио».
- `tests/server.test.ts` (Vitest) — `server.ts` с моками Apps Script-глобалов: `saveRowsIdempotent`
  (busy/no_sheet/duplicate/success/exception), prefs, `parseSessionProgress`, `backfillExerciseIds`, роутер `doPost`.

## Ограничения прототипа

- Источник правды по структуре — `DATA-CONTRACT.md`. Менять колонки — синхронно здесь и в коде.
- Вкладку «Активная» приложение не трогает.
