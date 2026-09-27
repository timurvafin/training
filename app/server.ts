/**
 * HTML-трекер тренировок — Apps Script backend (источник на TypeScript).
 * Серверный `server.gs` ГЕНЕРИРУЕТСЯ из этого файла (ui/gen-gs.mjs: esbuild снимает типы,
 * убираются import/export → глобальные функции/константы, как требует Apps Script). Не править server.gs руками.
 *
 * `import ... from './logic'` — только для типчека (tsc); генератор его удаляет, а функции logic
 * берутся из глобального logic.gs (тоже генерируется из logic.ts). Apps Script-глобалы
 * (SpreadsheetApp/LockService/…) типизированы через @types/google-apps-script.
 *
 * Контракт: app/DATA-CONTRACT.md
 */
import {
  parsePlanValues, validatePayload, validateCardioPayload,
  buildSessionRows, buildCardioRow, sanitizePrefs, parseSessionProgress, parseCardioProgress,
  planExerciseIds, backfillSessionIds,
  type Plan, type SessionPayload, type CardioPayload, type ValidationResult, type SaveResult, type SheetRow,
  type Prefs, type BootstrapResult, type ProgressMap,
} from './logic'

const PLAN_PREFIX = 'План: '   // план = вкладка с таким префиксом, напр. «План: fullbody»
const SESSIONS_SHEET = 'Сессии'
const SESSION_COL_COUNT = 16 // ширина «Сессии» — см. DATA-CONTRACT.md
const CARDIO_SHEET = 'Кардио'
const CARDIO_COL_COUNT = 12  // ширина «Кардио» — см. DATA-CONTRACT.md

function doGet(_e: GoogleAppsScript.Events.DoGet): GoogleAppsScript.HTML.HtmlOutput {
  return HtmlService.createHtmlOutputFromFile('index')
    .setTitle('Тренировка')
    .addMetaTag('viewport', 'width=device-width, initial-scale=1')
}

/**
 * JSON-API для нативного клиента: POST, тело `{ action, args }` (args — позиционные аргументы функции).
 * Ответ — `{ ok: true, result }` либо `{ ok: false, code: 'bad_request'|'bad_action'|'exception', error }`.
 * Ошибки save* (валидация/busy/…) приходят внутри result, как и в google.script.run. Контракт — DATA-CONTRACT.md.
 */
export function doPost(e: GoogleAppsScript.Events.DoPost): GoogleAppsScript.Content.TextOutput {
  const API: Record<string, (...args: any[]) => unknown> = {
    bootstrap, getPlan, listPlans, getProgress, saveSession, saveCardio, getPrefs, setPrefs,
  }
  let out: unknown
  let body: { action?: unknown; args?: unknown } | null = null
  try { body = JSON.parse((e && e.postData && e.postData.contents) || '') } catch (err) { body = null }
  const action = body && typeof body === 'object' ? String(body.action ?? '') : ''
  const args = body && body.args != null ? body.args : []
  if (!isOwner()) {
    // Defense in depth: deployment is "Only myself", but also require the caller to own the spreadsheet.
    out = { ok: false, code: 'forbidden', error: 'Доступ только владельцу таблицы' }
  } else if (!body || typeof body !== 'object' || !Array.isArray(args)) {
    out = { ok: false, code: 'bad_request', error: 'Ожидается JSON { action, args: [] }' }
  } else if (!Object.prototype.hasOwnProperty.call(API, action)) {
    out = { ok: false, code: 'bad_action', error: 'Неизвестный action: ' + action }
  } else {
    try { out = { ok: true, result: API[action](...args) } } catch (err) { out = { ok: false, code: 'exception', error: String(err) } }
  }
  return ContentService.createTextOutput(JSON.stringify(out)).setMimeType(ContentService.MimeType.JSON)
}

/** Caller (executeAs USER_ACCESSING) is the spreadsheet owner. */
function isOwner(): boolean {
  try {
    const me = Session.getEffectiveUser().getEmail()
    const owner = SpreadsheetApp.getActive().getOwner()
    return !!me && !!owner && owner.getEmail() === me
  } catch (e) { return false }
}

/** Список доступных планов = вкладки «План: <name>» → массив имён (без префикса). */
function listPlans(): string[] {
  return SpreadsheetApp.getActive().getSheets()
    .map((sh) => sh.getName())
    .filter((t) => t.indexOf(PLAN_PREFIX) === 0)
    .map((t) => t.slice(PLAN_PREFIX.length).trim())
}

/** Прочитать план из вкладки «План: <planName>». Если имя не задано/не найдено — первый план. */
function getPlan(planName?: string): Plan {
  const names = listPlans()
  if (!names.length) throw new Error('Нет вкладок «' + PLAN_PREFIX + '…»')
  const name = planName && names.indexOf(planName) >= 0 ? planName : names[0]
  const sheet = SpreadsheetApp.getActive().getSheetByName(PLAN_PREFIX + name)!
  const rng = sheet.getDataRange()
  const p = parsePlanValues(rng.getValues(), rng.getNotes()) // values + заметки ячеек (контекст упражнений)
  p.plan = name // имя плана (без префикса)
  return p
}

// === Серверные настройки (prefs) и единый bootstrap ===
// ВАЖНО: single-user storage. Доступ к web app — «только я» (Workspace), поэтому ScriptProperties
// (глобальные на скрипт) корректны как пер-пользовательское хранилище. Multi-user НЕ поддерживается.
const PREFS_PROP = 'PREFS'

/** Прочитать prefs: блоб PREFS (план/неделя/день/звук) — localStorage ломается в iframe на iOS. */
// `export` — для unit-тестов; gen-gs.mjs срезает его при генерации server.gs.
export function getPrefs(): Prefs {
  const props = PropertiesService.getScriptProperties()
  let stored: Prefs = {}
  try { stored = JSON.parse(props.getProperty(PREFS_PROP) || '{}') } catch (e) { stored = {} }
  return sanitizePrefs(stored)
}

/** Перезаписать prefs целиком (клиент шлёт полный снимок) — last-write-wins, без read-modify-write → без гонок. */
export function setPrefs(full: Prefs): { ok: true } {
  PropertiesService.getScriptProperties().setProperty(PREFS_PROP, JSON.stringify(sanitizePrefs(full)))
  return { ok: true }
}

/** Факт выполненных дней (read-only) для плана+недели: «Сессии» (силовые) + «Кардио». День → записанные подходы/поля. */
export function getProgress(planName: string, week: string): ProgressMap {
  const ss = SpreadsheetApp.getActive()
  const out: ProgressMap = {}
  const sessions = ss.getSheetByName(SESSIONS_SHEET)
  if (sessions && sessions.getLastRow() >= 2) {
    const m = parseSessionProgress(sessions.getDataRange().getValues(), planName, week)
    Object.keys(m).forEach((d) => { out[d] = m[d] })
  }
  const cardio = ss.getSheetByName(CARDIO_SHEET)
  if (cardio && cardio.getLastRow() >= 2) {
    const m = parseCardioProgress(cardio.getDataRange().getValues(), planName, week)
    Object.keys(m).forEach((d) => { out[d] = m[d] })
  }
  return out
}

/** Единый стартовый вызов: планы + prefs + план + progress за один round-trip. Приоритет плана: явный planName побеждает prefs. */
export function bootstrap(planName?: string): BootstrapResult {
  const prefs = getPrefs()
  const plans = listPlans()
  // No «План: …» tabs yet — let the client show its «no plan» screen instead of an exception.
  if (!plans.length) return { plans: [], prefs: prefs, plan: null, progress: {} }
  const plan = getPlan(planName || prefs.plan_name)
  const weeks = plan.weeks || []
  // Неделя для progress — сохранённая (если валидна), иначе дефолт (последняя) — как initAfterPlan на клиенте.
  const week = prefs.last_week && weeks.indexOf(prefs.last_week) >= 0 ? prefs.last_week : weeks[weeks.length - 1] || ''
  const progress = getProgress(plan.plan || '', week)
  return { plans: plans, prefs: prefs, plan: plan, progress: progress }
}

/**
 * Общий идемпотентный append в append-only лист.
 * Порядок: валидация (до lock) → lock → проверка session_id → запись.
 * buildRowsFn(payload, nowIso) → массив строк (для кардио — одна строка в массиве).
 */
function saveRowsIdempotent<P extends { session_id?: string }>(
  sheetName: string, colCount: number, payload: P,
  validateFn: (p: P) => ValidationResult, buildRowsFn: (p: P, now: string) => SheetRow[],
): SaveResult {
  // 1. Валидация (до lock — мусорные запросы не сериализуют запись)
  const v = validateFn(payload)
  if (!v.ok) return v

  // 2. Lock только вокруг чтения/записи листа
  const lock = LockService.getScriptLock()
  if (!lock.tryLock(30000)) return { ok: false, code: 'busy', error: 'Сервер занят, повтори через ↻' }
  try {
    const sheet = SpreadsheetApp.getActive().getSheetByName(sheetName)
    if (!sheet) return { ok: false, code: 'no_sheet', error: 'Вкладка «' + sheetName + '» не найдена' }

    // 3. Идемпотентность — session_id уже записан в колонке A?
    //    Серверный TextFinder вместо чтения всей колонки A (O(1) на стороне Sheets, не O(n) в JS).
    const lastRow = sheet.getLastRow()
    if (lastRow >= 2) {
      const found = sheet.getRange(2, 1, lastRow - 1, 1)
        .createTextFinder(String(payload.session_id))
        .matchEntireCell(true)
        .findNext()
      if (found) return { ok: true, written: 0, duplicate: true }
    }

    // 4. Append
    const rows = buildRowsFn(payload, new Date().toISOString())
    sheet.getRange(lastRow + 1, 1, rows.length, colCount).setValues(rows)
    return { ok: true, written: rows.length }
  } catch (err) {
    return { ok: false, code: 'exception', error: String(err) }
  } finally {
    lock.releaseLock()
  }
}

/** Идемпотентно записать силовую сессию (по подходам) в лист «Сессии». payload — см. DATA-CONTRACT.md. */
// `export` нужен для юнит-тестов (ui/tests/server.test.ts); gen-gs.mjs срезает его при генерации server.gs.
export function saveSession(payload: SessionPayload): SaveResult {
  return saveRowsIdempotent(SESSIONS_SHEET, SESSION_COL_COUNT, payload, validatePayload, buildSessionRows)
}

/** Идемпотентно записать кардио-тренировку (одна строка) в лист «Кардио». payload — см. DATA-CONTRACT.md. */
export function saveCardio(payload: CardioPayload): SaveResult {
  return saveRowsIdempotent(CARDIO_SHEET, CARDIO_COL_COUNT, payload, validateCardioPayload, (p, now) => [buildCardioRow(p, now)])
}

/**
 * One-off ADR-0002 backfill, run manually from the Apps Script editor: fills empty «Сессии» col 16 (exercise_id)
 * from the row's plan («План: <col B>») by exercise name, if that plan has an «ID» column. Idempotent.
 */
export function backfillExerciseIds(): { updated: number } {
  const ss = SpreadsheetApp.getActive()
  const sheet = ss.getSheetByName(SESSIONS_SHEET)
  if (!sheet || sheet.getLastRow() < 2) return { updated: 0 }
  const lock = LockService.getScriptLock()
  if (!lock.tryLock(30000)) throw new Error('Сервер занят, повтори позже')
  try {
    const values = sheet.getRange(1, 1, sheet.getLastRow(), SESSION_COL_COUNT).getValues()
    const idsByPlan: Record<string, Record<string, string>> = Object.create(null)
    for (let r = 1; r < values.length; r++) {
      const plan = String(values[r][1] ?? '').trim()
      if (!plan || plan in idsByPlan) continue
      const ps = ss.getSheetByName(PLAN_PREFIX + plan)
      idsByPlan[plan] = ps ? planExerciseIds(ps.getDataRange().getValues()) : {}
    }
    const res = backfillSessionIds(values, idsByPlan)
    if (res.updated) sheet.getRange(2, SESSION_COL_COUNT, res.column.length, 1).setValues(res.column)
    Logger.log('backfillExerciseIds: заполнено ' + res.updated)
    return { updated: res.updated }
  } finally {
    lock.releaseLock()
  }
}

/** Утилита для ручной проверки из редактора Apps Script. */
function _selftest(): Plan {
  const p = getPlan()
  let ex = 0
  ;(p.days || []).forEach((d) => { ex += d.exercises.length })
  Logger.log('Дней: ' + (p.days || []).length + ', упражнений всего: ' + ex)
  return p
}
