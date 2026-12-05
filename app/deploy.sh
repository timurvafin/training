#!/usr/bin/env bash
# Деплой трекера в Apps Script через clasp.
# Требует один раз: включить Apps Script API (https://script.google.com/home/usersettings)
# и `npx @google/clasp login`. Дальше — просто ./deploy.sh
#
# Пушится только JSON-API: server.gs + logic.gs (генерируются из *.ts) и appsscript.json.
# HTML-клиента нет (doGet удалён). Существующее боевое развёртывание обновляется (URL /exec не меняется).
set -euo pipefail
cd "$(dirname "$0")"

# SPREADSHEET_ID — из локального .env (gitignored, не в публичном репо). Шаблон — .env.example.
# deploy.sh уже cd'нул в свою директорию (см. выше), .env читается оттуда.
# shellcheck source=/dev/null
if [ -f .env ]; then set -a; . ./.env; set +a; fi
if [ -z "${SPREADSHEET_ID:-}" ]; then
  echo "❌ SPREADSHEET_ID не задан. Скопируй .env.example → .env и впиши ID таблицы Google Sheets." >&2
  exit 1
fi
CLASP="npx --yes @google/clasp"

if ! $CLASP show-authorized-user >/dev/null 2>&1; then
  echo "❌ Не залогинен в clasp. Выполни: npx @google/clasp login" >&2
  exit 1
fi

if [ ! -f .clasp.json ]; then
  echo "▶ Создаю привязанный скрипт к таблице…"
  [ -f appsscript.json ] && cp appsscript.json appsscript.json.bak
  $CLASP create-script --parentId "$SPREADSHEET_ID" --title "Тренировка-трекер" --rootDir .
  [ -f appsscript.json.bak ] && mv -f appsscript.json.bak appsscript.json
fi

echo "▶ Зависимости + тесты (logic.ts, server.ts)…"
npm install --no-audit --no-fund --silent
npm test

echo "▶ Типчек (logic.ts/server.ts) + генерация серверных .gs (logic.gs, server.gs)…"
npm run typecheck
npm run gen:gs

echo "▶ Push (server.gs + logic.gs (из *.ts), appsscript.json)…"
$CLASP push -f

# Обновляем существующее боевое (versioned, не @HEAD) развёртывание, чтобы URL не менялся.
DEP_ID="$($CLASP list-deployments 2>/dev/null | grep -v '@HEAD' | grep -oE 'AKfyc[A-Za-z0-9_-]+' | head -1 || true)"
if [ -n "$DEP_ID" ]; then
  echo "▶ Обновляю развёртывание $DEP_ID …"
  $CLASP create-deployment -i "$DEP_ID" -d "deploy"
else
  echo "▶ Создаю первое развёртывание…"
  OUT="$($CLASP create-deployment -d "v1" 2>&1)"; echo "$OUT"
  DEP_ID="$(printf '%s' "$OUT" | grep -oE 'AKfyc[A-Za-z0-9_-]+' | head -1 || true)"
fi

if [ -n "$DEP_ID" ]; then
  echo ""
  echo "✅ URL JSON-API (/exec): https://script.google.com/macros/s/$DEP_ID/exec"
else
  echo "⚠ Не удалось определить deploymentId — 'npx @google/clasp list-deployments'." >&2
fi
