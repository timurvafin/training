import { describe, it, expect, afterEach, vi } from 'vitest'
import { saveSession, saveCardio, getPrefs, setPrefs, doPost, backfillExerciseIds } from '../../server.ts'
import { parseSessionProgress } from '../../logic.ts'
import type { SessionPayload, CardioPayload } from '../../logic.ts'

// Юнит-тесты идемпотентного append (saveRowsIdempotent через saveSession/saveCardio). Все Apps Script-глобалы
// замоканы — проверяем порядок веток: валидация (до lock) → lock → дубликат → запись,
// + exception при записи (releaseLock в finally). tryLock/releaseLock — vi.fn, чтобы проверять «до lock».

function validPayload(extra: Record<string, unknown> = {}): SessionPayload {
  return {
    session_id: 'sess-1', plan: 'fullbody', week: 'Неделя 1', date: '2026-06-10',
    day: 'День 1', status: 'completed', feel: '8',
    sets: [{ name: 'Жим ногами', set_index: 1, is_warmup: false, reps: '10', weight: '120', rpe: '8', note: '' }],
    ...extra,
  } as SessionPayload
}
function validCardio(extra: Record<string, unknown> = {}): CardioPayload {
  return {
    session_id: 'card-1', plan: 'fullbody', week: 'Неделя 1', date: '2026-06-10',
    day: 'Кардио 1', type: 'Ходьба с уклоном', duration: '40', hr: '130', rpe: '6', note: '',
    ...extra,
  } as CardioPayload
}

// lockOk — удалось ли взять lock;
// sheet=null — вкладки нет; throwOnWrite — setValues бросает (ветка exception); иначе sheet переопределяет mock.
function mockGas({ lockOk = true, sheet = {} as Record<string, unknown> | null, throwOnWrite = false } = {}) {
  const captured: { rows: unknown } = { rows: null }
  const tryLock = vi.fn((_ms: number) => lockOk)
  const releaseLock = vi.fn()
  const g = globalThis as Record<string, unknown>
  g.LockService = { getScriptLock: () => ({ tryLock, releaseLock }) }
  const defaultSheet = {
    getLastRow: () => 1,
    getRange: () => ({
      createTextFinder: () => ({ matchEntireCell: () => ({ findNext: () => null }) }),
      setValues: (rows: unknown) => { if (throwOnWrite) throw new Error('boom'); captured.rows = rows },
    }),
  }
  g.SpreadsheetApp = {
    getActive: () => ({ getSheetByName: (_n: string) => (sheet === null ? null : { ...defaultSheet, ...sheet }) }),
  }
  return { captured, tryLock, releaseLock }
}

afterEach(() => {
  const g = globalThis as Record<string, unknown>
  delete g.PropertiesService
  delete g.LockService
  delete g.SpreadsheetApp
  delete g.ContentService
  delete g.Session
})

describe('saveRowsIdempotent (через saveSession)', () => {
  it('валидация (пустые sets) — ДО взятия lock', () => {
    const { tryLock } = mockGas()
    expect(saveSession(validPayload({ sets: [] }))).toMatchObject({ ok: false, code: 'no_sets' })
    expect(tryLock).not.toHaveBeenCalled()
  })

  it('busy: не удалось взять lock', () => {
    mockGas({ lockOk: false })
    expect(saveSession(validPayload())).toMatchObject({ ok: false, code: 'busy' })
  })

  it('no_sheet: вкладки нет', () => {
    mockGas({ sheet: null })
    expect(saveSession(validPayload())).toMatchObject({ ok: false, code: 'no_sheet' })
  })

  it('duplicate: session_id уже записан → written 0', () => {
    mockGas({
      sheet: {
        getLastRow: () => 5,
        getRange: () => ({
          createTextFinder: () => ({ matchEntireCell: () => ({ findNext: () => ({}) }) }),
          setValues: () => {},
        }),
      },
    })
    expect(saveSession(validPayload())).toMatchObject({ ok: true, duplicate: true, written: 0 })
  })

  it('success: новая запись → строки записаны, lock освобождён', () => {
    const { captured, releaseLock } = mockGas()
    expect(saveSession(validPayload())).toMatchObject({ ok: true, written: 1 })
    expect(captured.rows).toHaveLength(1)
    expect(releaseLock).toHaveBeenCalled()
  })

  it('exception при записи → code exception, lock освобождён (finally)', () => {
    const { releaseLock } = mockGas({ throwOnWrite: true })
    expect(saveSession(validPayload())).toMatchObject({ ok: false, code: 'exception' })
    expect(releaseLock).toHaveBeenCalled()
  })

  it('лишнее поле shared_secret от старого клиента игнорируется', () => {
    mockGas()
    expect(saveSession(validPayload({ shared_secret: 'x' }))).toMatchObject({ ok: true })
  })
})

describe('saveCardio', () => {
  it('success: одна строка в «Кардио»', () => {
    const { captured } = mockGas()
    expect(saveCardio(validCardio())).toMatchObject({ ok: true, written: 1 })
    expect(captured.rows).toHaveLength(1)
  })

  it('валидация: пустая длительность → no_duration', () => {
    mockGas()
    expect(saveCardio(validCardio({ duration: '' }))).toMatchObject({ ok: false, code: 'no_duration' })
  })
})

// Серверные prefs: ScriptProperties с реальным get/set в объекте. Глобальный afterEach чистит PropertiesService.
function mockProps(initial: Record<string, string> = {}) {
  const store: Record<string, string> = { ...initial }
  const g = globalThis as Record<string, unknown>
  g.PropertiesService = {
    getScriptProperties: () => ({
      getProperty: (k: string) => (k in store ? store[k] : null),
      setProperty: (k: string, v: string) => { store[k] = v },
    }),
  }
  return store
}

describe('prefs (getPrefs/setPrefs)', () => {
  it('setPrefs полным снимком → getPrefs возвращает их', () => {
    mockProps({ SHARED_SECRET: 'topsecret' })
    setPrefs({ plan_name: 'fullbody', last_week: 'Неделя 2', last_day: 'День 1', muted: true })
    const p = getPrefs()
    expect(p.plan_name).toBe('fullbody')
    expect(p.last_week).toBe('Неделя 2')
    expect(p.last_day).toBe('День 1')
    expect(p.muted).toBe(true)
    expect(p).not.toHaveProperty('secret') // SHARED_SECRET клиенту больше не отдаётся (ADR-0003)
  })

  it('whitelist: посторонние ключи в PREFS не пишутся', () => {
    const store = mockProps()
    setPrefs({ plan_name: 'X', secret: 'hack', evil: 'y' } as unknown as Parameters<typeof setPrefs>[0])
    expect(JSON.parse(store.PREFS)).toEqual({ plan_name: 'X' })
    expect(store.SHARED_SECRET).toBeUndefined()
  })

  it('пустой PREFS → getPrefs не падает', () => {
    mockProps()
    expect(getPrefs()).toEqual({})
  })
})

describe('parseSessionProgress (read-only факт)', () => {
  const H = ['session_id', 'plan', 'week', 'date', 'day', 'name', 'set_index', 'is_warmup', 'reps', 'weight', 'rpe', 'note', 'status', 'feel', 'saved_at']
  it('несколько сессий на день → берётся последняя по saved_at', () => {
    const values = [
      H,
      ['s1', 'fullbody', 'Неделя 1', '2026-06-01', 'День 1', 'Жим', '1', '', '10', '100', '8', '', 'completed', '7', '2026-06-01T10:00:00Z'],
      ['s2', 'fullbody', 'Неделя 1', '2026-06-03', 'День 1', 'Жим', '1', '', '12', '110', '9', '', 'completed', '8', '2026-06-03T10:00:00Z'],
    ]
    const m = parseSessionProgress(values, 'fullbody', 'Неделя 1')
    expect(m['День 1'].session_id).toBe('s2')
    expect(m['День 1'].sets[0].weight).toBe('110')
    expect(m['День 1'].feel).toBe('8')
  })

  it('фильтр по плану/неделе с trim; чужие строки игнорируются', () => {
    const values = [
      H,
      ['s1', ' fullbody ', ' Неделя 1 ', '2026-06-01', 'День 1', 'Жим', '1', '', '10', '100', '', '', 'completed', '', 't1'],
      ['s2', 'other', 'Неделя 1', '2026-06-01', 'День 2', 'Тяга', '1', '', '8', '50', '', '', 'completed', '', 't2'],
    ]
    const m = parseSessionProgress(values, 'fullbody', 'Неделя 1')
    expect(Object.keys(m)).toEqual(['День 1'])
  })

  it('exercise_id из 16-й колонки; старые строки без неё → пусто', () => {
    const values = [
      [...H, 'exercise_id'],
      ['s1', 'fullbody', 'Неделя 1', '', 'День 1', 'Жим', '1', '', '10', '', '', '', 'completed', '', 't1', 'bench'],
      ['s1', 'fullbody', 'Неделя 1', '', 'День 1', 'Тяга', '1', '', '10', '', '', '', 'completed', '', 't1'],
    ]
    const sets = parseSessionProgress(values, 'fullbody', 'Неделя 1')['День 1'].sets
    expect(sets.map((s) => s.exercise_id)).toEqual(['bench', ''])
  })
})

describe('backfillExerciseIds (разовый ADR-0002)', () => {
  it('читает планы строк, пишет колонку 16 только при изменениях', () => {
    const sessions = [
      ['h'],
      ['s1', 'fullbody', 'Неделя 1', '', 'День 1', 'Жим', 1, '', '10', '', '', '', 'completed', '', 't', ''],
      ['s2', 'Нет плана', 'Неделя 1', '', 'День 1', 'Жим', 1, '', '10', '', '', '', 'completed', '', 't', ''],
    ]
    const plan = [['day', 'name', 'warmup', 'ID', 'Неделя 1'], [1, 'Жим', '', 'bench', '8']]
    const writes: unknown[] = []
    const g = globalThis as Record<string, unknown>
    g.Logger = { log: () => {} }
    g.LockService = { getScriptLock: () => ({ tryLock: () => true, releaseLock: () => {} }) }
    const sheets: Record<string, unknown> = {
      'Сессии': {
        getLastRow: () => sessions.length,
        getRange: (r: number, c: number, n: number, w: number) => ({
          getValues: () => sessions,
          setValues: (v: unknown) => writes.push({ r, c, n, w, v }),
        }),
      },
      'План: fullbody': { getDataRange: () => ({ getValues: () => plan }) },
    }
    g.SpreadsheetApp = { getActive: () => ({ getSheetByName: (n: string) => sheets[n] ?? null }) }
    expect(backfillExerciseIds()).toEqual({ updated: 1 })
    expect(writes).toEqual([{ r: 2, c: 16, n: 2, w: 1, v: [['bench'], ['']] }])
    delete g.Logger
  })
})

// doPost: JSON-роутер для нативного клиента. ContentService замокан — возвращаем распарсенный JSON и MIME.
describe('doPost (JSON-API)', () => {
  function call(body: unknown, owner = 'me@example.com') {
    const g = globalThis as Record<string, unknown>
    let mime = ''
    g.ContentService = {
      MimeType: { JSON: 'application/json' },
      createTextOutput: (text: string) => {
        const o = { text, setMimeType: (m: string) => { mime = m; return o } }
        return o
      },
    }
    const ss = g.SpreadsheetApp as { getActive?: () => object } | undefined
    const active = ss && ss.getActive ? ss.getActive() : {}
    g.SpreadsheetApp = { ...(ss || {}), getActive: () => ({ ...active, getOwner: () => ({ getEmail: () => owner }) }) }
    g.Session = { getEffectiveUser: () => ({ getEmail: () => 'me@example.com' }) }
    const contents = typeof body === 'string' ? body : JSON.stringify(body)
    const res = doPost({ postData: { contents } } as unknown as GoogleAppsScript.Events.DoPost) as unknown as { text: string }
    return { json: JSON.parse(res.text), mime }
  }

  it('не владелец таблицы → forbidden, action не вызывается', () => {
    const g = globalThis as Record<string, unknown>
    g.SpreadsheetApp = { getActive: () => ({ getSheets: () => { throw new Error('must not be called') } }) }
    expect(call({ action: 'listPlans' }, 'other@example.com').json).toMatchObject({ ok: false, code: 'forbidden' })
  })

  it('listPlans → ok:true, result, MIME JSON', () => {
    const g = globalThis as Record<string, unknown>
    g.SpreadsheetApp = { getActive: () => ({ getSheets: () => [{ getName: () => 'План: fullbody' }, { getName: () => 'Сессии' }] }) }
    const { json, mime } = call({ action: 'listPlans' })
    expect(json).toEqual({ ok: true, result: ['fullbody'] })
    expect(mime).toBe('application/json')
  })

  it('args передаются позиционно (saveSession), ошибка валидации — внутри result', () => {
    mockGas()
    expect(call({ action: 'saveSession', args: [validPayload()] }).json).toEqual({ ok: true, result: { ok: true, written: 1 } })
    expect(call({ action: 'saveSession', args: [validPayload({ sets: [] })] }).json.result).toMatchObject({ ok: false, code: 'no_sets' })
  })

  it('неизвестный action (в т.ч. из прототипа) → bad_action', () => {
    expect(call({ action: 'doGet' }).json).toMatchObject({ ok: false, code: 'bad_action' })
    expect(call({ action: 'toString' }).json).toMatchObject({ ok: false, code: 'bad_action' })
  })

  it('битый JSON / args не массив → bad_request', () => {
    expect(call('{nope').json).toMatchObject({ ok: false, code: 'bad_request' })
    expect(call({ action: 'getPlan', args: 'x' }).json).toMatchObject({ ok: false, code: 'bad_request' })
  })

  it('исключение в функции → exception', () => {
    const g = globalThis as Record<string, unknown>
    g.SpreadsheetApp = { getActive: () => ({ getSheets: () => [] }) }
    expect(call({ action: 'getPlan', args: [] }).json).toMatchObject({ ok: false, code: 'exception' })
  })
})
