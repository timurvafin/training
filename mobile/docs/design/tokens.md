# Дизайн-токены — iOS-приложение трекера (Flutter)

Фаза 1, шаг 2 плана Flutter-переписывания. Источник: скил `ui-ux-pro-max` (`--design-system "fitness workout tracker gym dark"`,
`--stack flutter`, `--domain ux/color`, `references/pro-rules.md`) + Apple HIG. Поведение экрана — [`app/SPEC.md`](../../../app/SPEC.md).

**Платформа — только iOS, нативный стиль.** Скил для «Fitness/Gym» предложил энергичный стиль (оранжевый primary `#F97316`,
зелёный CTA, шрифт Barlow Condensed, блоки и крупные секции). Для нас **отклонено**: это лендинговый маркетинговый стиль,
а у нас рабочий инструмент между подходами. Оранжевый как акцент ещё и сталкивается с семантикой разминки и переотдыха.
Берём: системный шрифт (SF Pro), палитру на базе iOS system/semantic colors, приглушённый фон, цвет только для смысла.
Из рекомендаций скила оставлены: контраст ≥ 4.5:1, тач-цели ≥ 44pt, тёмная тема, Reduce Motion, TextScaler, Semantics.

Контекст, под который подобраны значения: одна рука, потные пальцы, взгляд на 1–2 с между подходами, тёмный зал или яркий свет.
Отсюда крупные цифры, крупные цели, состояния не только цветом, контраст с запасом.

**Ревизия 2026-09-27** (ревью дизайн-лида, [`design-review-2026-09-27.md`](design-review-2026-09-27.md)): меньше рамок и цветных полей в строке подхода,
единый язык «план / введено», segmented ближе к нативному, чип прогресса на карточке, прогресс дня, «Дальше: …» в доке.
Изменённые и новые токены помечены **(2026-09-27)**.

---

## 1. Цвета

Все hex непрозрачные. У Apple `secondaryLabel`/`tertiaryLabel` полупрозрачные: `#3C3C43` при 60% на белом даёт ≈ 3.4:1,
это ниже 4.5:1. Поэтому label-цвета заданы непрозрачными и затемнены или осветлены до порога.
Акценты и статусы взяты у Apple из «accessible» вариантов system colors (Increase Contrast) и подогнаны до ≥ 4.5:1 на всех трёх поверхностях.

Контраст — WCAG 2.x, считался скриптом по относительной яркости. `bg` / `surface` / `elevated` — контраст на каждой поверхности.

### Light

| Токен | Hex | Контраст bg / surface / elevated | Где и зачем |
|---|---|---|---|
| `background` | `#F2F2F7` | — | Фон экрана (= iOS `systemGroupedBackground`) |
| `surface` | `#FFFFFF` | — | Карточки упражнений, кардио-форма (= `secondarySystemGroupedBackground`) |
| `surfaceElevated` | `#FFFFFF` | — | Док таймера, bottom sheet'ы. Отделяются материалом и тенью (§6), не цветом |
| `fill` | `#F2F2F7` | — | Фон полей ввода (повт/вес/RPE), степпера |
| `label` | `#000000` | 18.8 / 21.0 / 21.0 | Основной текст, значения в полях |
| `secondaryLabel` | `#55555A` | 6.6 / 7.4 / 7.4 | Подписи колонок, отдых `120с`, «кг» |
| `tertiaryLabel` | `#6C6C70` | 4.7 / 5.2 / 5.2 (на `focusNext` 4.6) | Строка сборки, placeholder кардио. Несёт смысл, поэтому тоже ≥ 4.5 |
| `planValue` **(2026-09-27)** | = `secondaryLabel`, вес 400 | 6.6 на `fill`, 6.5 на `focusNext` | Значение из плана, не тронутое пользователем: placeholder повторов и предзаполненный вес. Введённое/изменённое — `label`, вес 600 |
| `separator` | `#C6C6C8` | 1.7 к surface | Разделители строк. Декоративные, 3:1 не нужно |
| `controlBorder` | `#8E8E93` | 3.3 к surface | Граница полей повт/вес, степпера и ✓-кнопки в пустом состоянии (non-text, ≥ 3:1). У RPE в строке подхода рамки нет **(2026-09-27)** |
| `accent` | `#0058D0` | 5.7 / 6.4 / 6.4 | Кнопки, активный таб, прогресс таймера, фокус. Текст на accent — `#FFFFFF` (6.4) |
| `success` | `#1E7D34` | 4.7 / 5.2 / 5.2 | «Отправлено ✓», ✓ таба завершённого дня. Текст на success — белый (5.2) |
| `done` | `#1E7D34` | 5.2 к surface | Выполненный подход: заливка ✓, значения строки — `secondaryLabel`. **Тинта строки больше нет (2026-09-27)** |
| `doneBackground` | `#EAF6EC` | success на нём 4.7 | Только фон чипа «3 из 3 ✓» на карточке **(2026-09-27)** |
| `focusNext` | фон `#E8F0FC` + полоса `accent` 4pt слева | label 18.3, `planValue` 6.5 | Следующий невыполненный подход — единственная тонированная строка карточки. Фон к surface всего 1.15, поэтому **полоса (6.4 к surface) и жирный номер обязательны** |
| `segmentTrack` / `segmentThumb` **(2026-09-27)** | трек = `fill` `#F2F2F7`, «таблетка» `#FFFFFF` + тень `0 3 8 rgba(0,0,0,.12)` и обводка 0.5pt `rgba(0,0,0,.04)` | label на таблетке 21.0; ✓ success на треке 4.7 | Выбранный сегмент дней, как `UISegmentedControl`. Таблетка к треку 1.1 — выбор несут ещё тень и вес шрифта (600 vs 400), не цвет |
| `dayProgress` **(2026-09-27)** | полоса `success` на треке `separator`, текст `secondaryLabel` | полоса 3.05 к треку (трек `fill` на баре не виден — 1.08); текст 7.3 на баре | Прогресс дня под сегментами. Полоса дублирует текст «Выполнено N из M» |
| `warning` / `overrest` | текст `#8A5A00`, полоса `#B87A00` | текст 5.3 / 5.9 / 5.9; полоса 3.6 к elevated | Переотдых: «Отдых окончен +M:SS», янтарная полоса, предупреждения |
| `danger` | `#C8001A` | 5.4 / 6.1 / 6.1 | «Отказ: …», удаление подхода, «Начать заново». Текст на danger — белый (6.1) |
| `warmup` | `#B83A00` | 5.2 / 5.8 / 5.8 | Иконка-пламя и номер разминочного подхода |
| `disabled` | `label` × 30% opacity | — | Заблокированный день и неактивные кнопки. Плюс иконка замка, одного цвета мало |
| `scrim` | `#000000` × 40% | — | Под bottom sheet |

### Dark

Фон — чистый чёрный (`#000000`, OLED). Иерархия в тёмной теме — светлее поверхность, а не тень (как в iOS).

| Токен | Hex | Контраст bg / surface / elevated | Где и зачем |
|---|---|---|---|
| `background` | `#000000` | — | = `systemBackground` dark |
| `surface` | `#1C1C1E` | — | = `secondarySystemBackground` dark |
| `surfaceElevated` | `#2C2C2E` | — | = `tertiarySystemBackground` dark: док, sheet'ы |
| `fill` | `#2C2C2E` | — | Поля ввода на surface |
| `dockButton` | `#3A3A3C` | — | Кнопки дока таймера (фон дока = `#2C2C2E`, кнопки иначе сливаются); в light = `fill` |
| `label` | `#FFFFFF` | 21.0 / 17.0 / 13.9 | |
| `secondaryLabel` | `#AEAEB2` | 9.5 / 7.7 / 6.3 | |
| `tertiaryLabel` | `#98989F` | 7.3 / 5.9 / 4.9 | Строка сборки, placeholder кардио (на `fill` 4.9) |
| `planValue` | = `secondaryLabel` `#AEAEB2`, вес 400 | 6.3 на `fill`, 7.1 на `focusNext` | |
| `separator` | `#38383A` | 1.5 к surface | Декоративные |
| `controlBorder` | `#7C7C80` | 4.1 к surface | |
| `accent` | `#4DA3FF` | 8.0 / 6.5 / 5.3 | Текст на accent — **`#000000`** (8.0; белый дал бы только 2.6) |
| `success` | `#34D05A` | 10.3 / 8.4 / 6.9 | Текст на success — чёрный |
| `done` | `#34D05A` | 8.4 к surface | Тинта строки нет |
| `doneBackground` | `#0F2A16` | success на нём 7.6 | Фон чипа «все ✓» |
| `focusNext` | фон `#10233F` + полоса `accent` 4pt | label 15.7 | Фон к surface 1.08, полоса обязательна |
| `segmentTrack` / `segmentThumb` | трек = `fill` `#2C2C2E`, таблетка `#636366` (как iOS dark), без тени | label на таблетке 6.0; ✓ на треке 6.9 | ✓ на выбранной таблетке — цветом `label` (success на `#636366` дал бы 2.9) |
| `dayProgress` | полоса `success` на `separator` `#38383A` | 5.8 к треку; текст 6.9 на баре | |
| `warning` / `overrest` | `#FFC53D` (текст и полоса) | 13.3 / 10.8 / 8.8 | |
| `danger` | `#FF6B6B` | 7.6 / 6.1 / 5.0 | Текст на danger — чёрный (7.6) |
| `warmup` | `#FF8F4D` | 9.3 / 7.5 / 6.2 | |
| `disabled` | `label` × 30% | — | + иконка замка |
| `scrim` | `#000000` × 60% | — | Под sheet'ом на чёрном фоне 40% не видно |

### Состояния: цвет + второй признак

Цвет нигде не единственный индикатор.

| Состояние | Цвет | Второй признак |
|---|---|---|
| Подход выполнен | `done` (только ✓) | Заливка ✓ (`checkmark`), значения строки приглушены (`secondaryLabel`) |
| Следующий подход | `focusNext` | Полоса слева 4pt, номер `headline` 700 |
| Значение из плана / введено | `planValue` / `label` | Вес шрифта 400 / 600 |
| Выбранный день | `segmentThumb` | Поднятая таблетка (тень), вес 600 vs 400, VoiceOver `selected` |
| Все рабочие подходы карточки | `success` на `doneBackground` | Иконка ✓ в чипе, текст «3 из 3» |
| Разминка | `warmup` | Иконка `flame.fill` вместо номера |
| День заблокирован / только чтение | `disabled` | Иконка `lock.fill` в баннере, нет степпера |
| Таймер: идёт | `accent` | Цифры обратного отсчёта |
| Таймер: пауза | `secondaryLabel` | Иконка `pause.fill`, цифры не меняются |
| Таймер: переотдых | `overrest` | Текст «Отдых окончен», счёт `+M:SS`, сигнал |
| Sync: отправка | `secondaryLabel` | `arrow.up.circle` + «Отправляем…» (без спиннера-бесконечности, см. §7) |
| Sync: ок | `success` | `checkmark.circle.fill` + «Отправлено в таблицу» |
| Sync: нет сети | `warning` | `wifi.slash` + «Нет сети — Повторить» |
| Sync: отказ | `danger` | `exclamationmark.triangle.fill` + «Отказ: <причина> — Повторить» |

## 2. Типографика

Шрифт — системный SF Pro (Flutter на iOS: `CupertinoTextThemeData` по умолчанию берёт `CupertinoSystemText`/`CupertinoSystemDisplay`).
Свои шрифты не подключаем. Размеры — iOS text styles при стандартном Dynamic Type (Large).

| iOS style | pt / вес | Где используем |
|---|---|---|
| `largeTitle` | 34 regular | Не используем на рабочем экране (не хватает места). Экран загрузки/ошибки старта |
| `title1` | 28 regular | — |
| `title2` | 22 bold | Заголовок sheet'ов («Как прошла в целом?») |
| `title3` | 20 semibold | Название упражнения на карточке |
| `headline` | 17 semibold | Табы дней, номер следующего подхода, кнопки |
| `body` | 17 regular | Значения повт/вес/RPE в строках подходов, поля кардио |
| `callout` | 16 regular | Заметка 💡 (текст тренера), баннеры |
| `subheadline` | 15 regular | Select недели, строка синхронизации, прогресс дня, «Дальше: …» в доке; 600 — чип «0 из 3» |
| `footnote` | 13 regular | Отдых под номером (`120с`), подписи колонок, «кг» |
| `caption1` | 12 regular | — (счётчик карточки переехал в чип `subheadline` 600, 2026-09-27) |
| `caption2` | 11 regular | Только строка сборки в ⚙. Не для смысловых данных |

Свои стили (производные):

| Токен | База | Где |
|---|---|---|
| `timerDisplay` | 48 semibold, `tabularFigures` | Время в доке таймера. Читается с вытянутой руки |
| `setValue` | `body` 17 → **20**, `tabularFigures` | Повторы и вес в строке подхода: главные цифры экрана. Введённое — 600 `label`, из плана — 400 `planValue` (2026-09-27) |
| `numeric` | любой стиль + `FontFeature.tabularFigures()` | Все числа: вес, повторы, RPE, счётчики, `+M:SS`, пульс. Цифры не «прыгают» при изменении |

Dynamic Type: все стили масштабируются через `MediaQuery.textScalerOf(context)` (не `textScaleFactor`, он устарел).
Исключение — док таймера: `textScaler.clamp(maxScaleFactor: 1.6)`, иначе на AX-размерах он закроет пол-экрана.
На крупных размерах строка подхода переносится в две строки (номер + поля), горизонтального скролла нет.

## 3. Spacing

Шкала 4pt, ритм 8.

| Токен | pt | Где |
|---|---|---|
| `space1` | 4 | Внутри составных элементов (иконка ↔ текст) |
| `space2` | 8 | Минимальный зазор между тач-целями, между полями в строке |
| `space3` | 12 | Паддинг строки подхода по вертикали |
| `space4` | 16 | Паддинг карточки, боковой gutter экрана |
| `space5` | 20 | Паддинг sheet'а |
| `space6` | 24 | Между карточками упражнений, над первой карточкой |
| `space8` | 32 | Над «Завершить тренировку» (24 после карточки + 8), секции в ⚙ |

Ритм по уровням (2026-09-27, `pro-rules` «Section spacing hierarchy» 16/24/32): **16** — внутри карточки (паддинг, шапка);
**24** — между карточками; **32** — перед главным действием ленты. Колонки «Повт / Вес / RPE» в шапке карточки
повторяют сетку строки (`44 · 8 · 10fr · 8 · 13fr · 8 · 48 · 8 · 56`), поэтому подписи стоят по центру своих полей.

Боковой gutter — 16pt на телефоне (iOS layout margin), 20pt на Pro Max/landscape. Низ ленты — отступ на высоту дока + safe area,
чтобы последняя карточка не пряталась под док.

## 4. Радиусы

Скругления — continuous (squircle) как в iOS: `RoundedSuperellipseBorder` (Flutter ≥ 3.32) или `ContinuousRectangleBorder` с двойным радиусом.

| Токен | pt | Где |
|---|---|---|
| `radiusSmall` | 8 | Поля ввода, ✓-кнопка, чипы |
| `radiusMedium` | 12 | Карточки упражнений, баннеры |
| `radiusLarge` | 16 | Док таймера (верхние углы) |
| `radiusSheet` | 10 | Системный у `CupertinoSheetRoute`/`showCupertinoModalPopup` — не переопределяем |
| `radiusFull` | 999 | Пилюли (табы-сегменты, «−15»/«+15») |

## 5. Тач-цели

Руки потные, взгляд короткий — берём с запасом над минимумом HIG 44pt.

| Токен | pt | Где |
|---|---|---|
| `touchMin` | 44 | Абсолютный минимум для всего: ⚙, флаг, табы, RPE, степпер −/+ |
| `touchPrimary` | 52 | ✓ подхода, поля повт/вес (высота строки подхода ≥ 52) |
| `touchDock` | 56 | Кнопки дока: −15 / +15 / «Пропустить» / «Готово», тап по времени |
| `touchGap` | 8 | Минимальный зазор между соседними целями |

Если иконка меньше цели — хит-зона расширяется паддингом (визуал 22–24pt, цель 44+). Иконки: `iconSm 17`, `iconMd 22`, `iconLg 28`.

## 6. Elevation и тени

iOS почти не использует тени. Иерархия — цветом поверхности и материалом.

| Уровень | Light | Dark |
|---|---|---|
| 0 — фон | `background` | `background` |
| 1 — карточка | `surface`, без тени | `surface` |
| 2 — док таймера | Бар-материал: `surfaceElevated` 85% + `BackdropFilter` blur 20, верхний `separator` 0.5pt, тень `0 -1 8 rgba(0,0,0,.06)` | `surfaceElevated`, без тени |
| 3 — sheet | Системный `CupertinoSheetRoute` / `CupertinoActionSheet` + `scrim` | То же |

Липкий верх (шапка/табы) — тот же бар-материал, что у дока, как `CupertinoNavigationBar`.

## 7. Motion

| Токен | мс | Кривая | Где |
|---|---|---|---|
| `durPress` | 100 | `easeOut` | Отклик на нажатие (opacity 1 → 0.6, без изменения размеров) |
| `durState` | 200 | `easeInOut` | ✓ выполнен, смена focusNext, смена строки sync |
| `durDock` | 300 | `Curves.easeOutCubic` вход, 200 выход | Появление/скрытие дока таймера |
| `durSheet` | системная | системная | Sheet'ы — не переопределяем |
| Прогресс таймера | 1000 | `linear` | Полоса убывает посекундно |

Переход в переотдых — смена цвета за `durState` + сигнал (звук/вибрация по R-TMR-3), без мигания.
Haptics: `HapticFeedback.lightImpact` на ✓, `mediumImpact` на окончание отдыха (вместе с сигналом, если он не выключен в ⚙).

**Reduce Motion** (`MediaQuery.disableAnimationsOf(context)`): док и баннеры появляются кроссфейдом 150 мс вместо сдвига,
тинт строк меняется мгновенно, полоса таймера остаётся (это данные, не декор). Индикатор «Отправляем…» — статичная иконка, не крутится.

## 8. Иконки (SF Symbols)

Один стиль: `.fill` для состояний и иконок-кнопок, outline — не смешиваем на одном уровне. Исключение — кнопки панели (⚙ в шапке): контурные, как системные bar buttons (HIG; аудит 2026-12-06). Эмодзи в UI не используются
(🔥, 💡, ✓ из веб-версии заменяются символами). Иконка-кнопка без текста получает `Semantics(label: …)`.

| Действие / состояние | SF Symbol | Кандидат в `CupertinoIcons` |
|---|---|---|
| Завершить тренировку (флаг) | `flag.checkered` (или `flag.fill`) | `flag_fill` |
| Настройки | `gearshape` | `gear_alt` |
| Подход выполнен | `checkmark.circle.fill` (пусто — `circle`) | `checkmark_circle_fill` / `circle` |
| Разминка | `flame.fill` | `flame_fill` |
| Заметка тренера | `lightbulb.fill` | `lightbulb_fill` |
| Таймер отдыха | `timer` | `timer` |
| Пауза / продолжить | `pause.fill` / `play.fill` | `pause_fill` / `play_fill` |
| Пропустить отдых | `forward.end.fill` | `forward_end_fill` |
| Кардио-день | `figure.run` (или `heart.fill`) | нет `figure.run` → `heart_fill` |
| Степпер подходов | `plus` / `minus` | `plus` / `minus` |
| Заблокированный день | `lock.fill` | `lock_fill` |
| Начать заново | `arrow.counterclockwise` | `arrow_counterclockwise` |
| Sync: отправка | `arrow.up.circle` | `arrow_up_circle` |
| Sync: ок | `checkmark.circle.fill` | `checkmark_circle_fill` |
| Sync: нет сети | `wifi.slash` | `wifi_slash` |
| Sync: отказ | `exclamationmark.triangle.fill` | `exclamationmark_triangle_fill` |
| Повторить | `arrow.clockwise` | `arrow_clockwise` |

Имена в `CupertinoIcons` сверить при scaffold (SDK локально не установлен).

## 9. Соответствие → Flutter

Цвета — через `CupertinoDynamicColor.withBrightness(color:, darkColor:)` (или `withBrightnessAndContrast`, если зададим
Increase Contrast-варианты). Там, где значение совпадает с системным, берём `CupertinoColors.*`.
Корень — `CupertinoApp(theme: CupertinoThemeData(...))`. `ThemeData` нужен, только если придётся брать Material-виджет.
Тогда его `ColorScheme` строится из тех же токенов. Нестандартные токены (`warmup`, `overrest`, `focusNext`, `done`) — свой класс
`AppColors` с `resolveFrom(context)`, доступ через `context`, без хардкода hex в виджетах.

| Токен | Flutter |
|---|---|
| `background` | `CupertinoColors.systemGroupedBackground` (light) / `systemBackground` (dark) → `CupertinoThemeData.scaffoldBackgroundColor` |
| `surface` | `CupertinoColors.secondarySystemGroupedBackground` (light `#FFFFFF`, dark `#1C1C1E`) |
| `surfaceElevated` | `CupertinoColors.tertiarySystemBackground` (dark `#2C2C2E`); `barBackgroundColor` — с альфой 0.85 |
| `fill` | `CupertinoDynamicColor.withBrightness(#F2F2F7, #2C2C2E)` |
| `label` | `CupertinoColors.label` → `CupertinoTextThemeData.textStyle.color` |
| `secondaryLabel` / `tertiaryLabel` | **свои** непрозрачные (`#55555A`/`#AEAEB2`, `#6C6C70`/`#98989F`) — системные полупрозрачные не дают 4.5:1 |
| `separator` | `CupertinoColors.opaqueSeparator` |
| `controlBorder` | `CupertinoDynamicColor.withBrightness(#8E8E93, #7C7C80)` |
| `accent` | `CupertinoThemeData.primaryColor = withBrightness(#0058D0, #4DA3FF)`; `primaryContrastingColor = withBrightness(#FFFFFF, #000000)` |
| `success` / `done` | `withBrightness(#1E7D34, #34D05A)` (не `systemGreen` — 2.2:1 на белом) |
| `warning` / `overrest` | `withBrightness(#8A5A00, #FFC53D)`; полоса light `#B87A00` |
| `danger` | `withBrightness(#C8001A, #FF6B6B)` (не `systemRed` — 3.6:1 на белом) |
| `warmup` | `withBrightness(#B83A00, #FF8F4D)` |
| `scrim` | `CupertinoColors.black.withValues(alpha: .4 / .6)` |
| iOS text styles | `CupertinoTextThemeData`: `navLargeTitleTextStyle`, `navTitleTextStyle`, `textStyle` (body), `actionTextStyle`, `tabLabelTextStyle`, `pickerTextStyle`. Остальные (title2/3, footnote, caption) — свой `AppText` с теми же pt |
| `tabularFigures` | `TextStyle(fontFeatures: [FontFeature.tabularFigures()])` |
| Dynamic Type | `MediaQuery.textScalerOf(context)`; для дока `.clamp(maxScaleFactor: 1.6)` |
| Reduce Motion | `MediaQuery.disableAnimationsOf(context)` |
| Spacing / radius / touch | `abstract final class AppSpace/AppRadius/AppTouch` с `static const double` |

## 10. Pre-delivery чек-лист скила (применимые пункты)

Проверено на уровне токенов. Отмеченное «→ сборка» проверяется на устройстве, когда будет UI.

- [x] Эмодзи не используются как иконки — SF Symbols, один стиль (`.fill`).
- [x] Семантические токены, без hex в виджетах (§9).
- [x] Основной и вторичный текст ≥ 4.5:1 в light и dark, посчитано для каждой поверхности (§1). Tertiary тоже ≥ 4.5 (placeholder несёт плановые повторы).
- [x] Границы контролов ≥ 3:1 в обеих темах (`controlBorder` 3.3 / 4.1). Полоса переотдыха ≥ 3:1.
- [x] Scrim задан отдельно для тёмной темы (60%).
- [x] Цвет не единственный индикатор — у каждого состояния есть второй признак (§1, таблица состояний).
- [x] Тач-цели ≥ 44pt, основные 52–56pt, зазор ≥ 8pt (§5).
- [x] Нажатие — opacity без изменения размеров, 100 мс (§7).
- [x] Длительности — токены по контексту, а не одна на всё (§7).
- [x] Reduce Motion и Dynamic Type учтены (§2, §7).
- [x] Шкала 4/8 (§3). Safe area и отступ ленты под док (§3).
- [ ] → сборка: Dynamic Type на AX-размерах (перенос строки подхода, clamp дока), 375pt (iPhone SE/mini) и landscape.
- [ ] → сборка: VoiceOver — порядок фокуса, `Semantics` у иконок-кнопок, состояние ✓ (selected).
- [ ] → сборка: disabled-состояния неинтерактивны, не только выглядят бледно.
- [ ] → сборка: читаемость в зале (яркий свет, экран на средней яркости) — визуальная проверка.
- Не применимо: brand logos, auth/пароли, авторотация контента, планшет (только iPhone), формы с множеством ошибок (одно поле длительности кардио).

## 11. Открыто

- **Increase Contrast.** Сейчас одна пара light/dark. Для яркого зала можно добавить high-contrast варианты через
  `CupertinoDynamicColor.withBrightnessAndContrast` — решить после проверки на устройстве.
- **SF Symbols vs `CupertinoIcons`.** `CupertinoIcons` — подмножество, `figure.run` и `flag.checkered` там нет. Варианты:
  замены из таблицы §8 или нативные SF Symbols через platform-пакет. Решить на scaffold.
- **Акцент.** Выбран синий (близко к `systemBlue`, затемнён до 6.4:1). Альтернатива — нейтральный/индиго, если синий будет спорить с прогрессом таймера. Нужна оценка на макете.
- **Размер `timerDisplay`** (48pt) и `setValue` (20pt) — проверить в зале на реальном хвате.
