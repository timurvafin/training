import { describe, it, expect, afterEach, vi } from 'vitest'
import { saveSession, saveCardio, getPrefs, setPrefs } from '../../server.ts'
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
})
