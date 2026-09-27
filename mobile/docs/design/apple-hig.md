# Apple HIG (iOS): выжимка для трекера тренировок

**Назначение:** правила Apple Human Interface Guidelines, которые относятся к нативному iOS-трекеру силовых (Flutter). Экран «день»: выбор недели, табы дней, карточки упражнений со строками подходов (повторы / вес / RPE / ✓), степпер подходов, таймер отдыха в доке снизу, кардио-форма, sheets завершения и настроек, статус синхронизации, подтверждения. Условия зала: потные руки, одна рука, короткие взгляды, телефон может заблокироваться.

**Дата сборки:** 2026-09-27. Всё взято из текста страниц HIG (JSON-эндпоинт `developer.apple.com/tutorials/data/design/human-interface-guidelines/<slug>.json`). Метка **[не подтверждено]** стоит там, где HIG конкретного числа или правила не даёт.

**Источники** (база `https://developer.apple.com/design/human-interface-guidelines/`, в тексте ссылки даны по slug):
[layout](https://developer.apple.com/design/human-interface-guidelines/layout) ·
[tab-bars](https://developer.apple.com/design/human-interface-guidelines/tab-bars) ·
[segmented-controls](https://developer.apple.com/design/human-interface-guidelines/segmented-controls) ·
[typography](https://developer.apple.com/design/human-interface-guidelines/typography) ·
[color](https://developer.apple.com/design/human-interface-guidelines/color) ·
[dark-mode](https://developer.apple.com/design/human-interface-guidelines/dark-mode) ·
[buttons](https://developer.apple.com/design/human-interface-guidelines/buttons) ·
[sheets](https://developer.apple.com/design/human-interface-guidelines/sheets) ·
[alerts](https://developer.apple.com/design/human-interface-guidelines/alerts) ·
[action-sheets](https://developer.apple.com/design/human-interface-guidelines/action-sheets) ·
[pickers](https://developer.apple.com/design/human-interface-guidelines/pickers) ·
[steppers](https://developer.apple.com/design/human-interface-guidelines/steppers) ·
[text-fields](https://developer.apple.com/design/human-interface-guidelines/text-fields) ·
[virtual-keyboards](https://developer.apple.com/design/human-interface-guidelines/virtual-keyboards) ·
[toggles](https://developer.apple.com/design/human-interface-guidelines/toggles) ·
[playing-haptics](https://developer.apple.com/design/human-interface-guidelines/playing-haptics) ·
[feedback](https://developer.apple.com/design/human-interface-guidelines/feedback) ·
[notifications](https://developer.apple.com/design/human-interface-guidelines/notifications) ·
[managing-notifications](https://developer.apple.com/design/human-interface-guidelines/managing-notifications) ·
[live-activities](https://developer.apple.com/design/human-interface-guidelines/live-activities) ·
[loading](https://developer.apple.com/design/human-interface-guidelines/loading) ·
[progress-indicators](https://developer.apple.com/design/human-interface-guidelines/progress-indicators) ·
[accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility) ·
[voiceover](https://developer.apple.com/design/human-interface-guidelines/voiceover) ·
[motion](https://developer.apple.com/design/human-interface-guidelines/motion) ·
[sf-symbols](https://developer.apple.com/design/human-interface-guidelines/sf-symbols) ·
[app-icons](https://developer.apple.com/design/human-interface-guidelines/app-icons)

---

## 1. Layout & safe area

- **Самое важное ставить сверху и у leading-края**: люди читают сверху вниз ([layout]). → Сверху неделя и день, ниже упражнения по порядку. Статус синхронизации держать компактным, без спора за верх экрана.
- **Группировать связанное** отступами, container shapes и разделителями ([layout]). → Одна карточка на упражнение, строки подходов внутри неё. Между карточками пустое место.
- **Уважать safe area**: Dynamic Island, status bar, tab bar и toolbar не должны перекрывать контент ([layout]). → Док таймера кладём над home indicator внутри safe area, у последней карточки нижний inset не меньше высоты дока.
- **Раскладку выбирать по size classes, не по модели устройства или ориентации** ([layout]). → Во Flutter опираемся на `MediaQuery.size` и `padding`, а не на модель iPhone.
- **Готовиться к изменению размера текста**: соседние по горизонтали элементы на крупном шрифте перестраиваются в столбик, строки растут в высоту ([layout], [typography]). → На AX-размерах строка подхода «повт | вес | RPE | ✓» переходит в две строки.
- **Progressive disclosure**: меньше контента на старте ([layout]). → Заметки к упражнению (💡) свёрнуты, раскрываются тапом.
- Числовые значения стандартных полей layout (16/20 pt) **[не подтверждено]**: в тексте HIG их нет, есть только отсылка к системным margins и layout guides.

## 2. Navigation: tab bar или segmented control

- **Tab bar служит навигацией между разделами приложения, а не действиями** ([tab-bars]). Для действий над текущим видом нужен toolbar. → Дни одной недели не являются разделами приложения, поэтому tab bar для них не подходит.
- **Segmented control нужен для переключения между тесно связанными subviews**. Для совершенно разных разделов HIG советует tab bar ([segmented-controls], iOS). → **Дни 1–4 делаем segmented control** сверху экрана.
- **На iPhone не больше ~5 сегментов**, ширина сегментов одинаковая, внутри либо только текст, либо только иконки, подписи существительными ([segmented-controls]). → 3–4 сегмента «День 1 … День 4». Отметку «день завершён» не делаем смешанной иконкой в сегменте: показываем её отдельно, например в заголовке дня.
- **Не смешивать в одном segmented control выбор и действия** ([segmented-controls]). → «Добавить день» и «Завершить» в сегменты не кладём.
- **Короткий список лучше показывать pull-down button, средний и длинный подходит для picker** ([pickers]). → Неделю выбираем pull-down/menu-кнопкой «Неделя N ▾». Если недель станет много, переходим на picker.
- **Tab bar не прячут и его кнопки не отключают** ([tab-bars]). → Если позже появятся разделы (история, программа), tab bar должен быть виден всегда, иконки брать из SF Symbols (fill), подписи из одного слова.

## 3. Typography & Dynamic Type

- **Использовать встроенные text styles**: так работают Dynamic Type и крупные accessibility-размеры ([typography]). → Во Flutter берём `TextTheme`, стили связываем с iOS-стилями, `textScaler` не блокируем.
- **Дефолтный размер на iOS 17 pt, минимальный 11 pt** ([accessibility], [typography]).
- **Поддерживать увеличение текста минимум до 200 %** ([accessibility]).
- **Не использовать Ultralight, Thin и Light**, брать Regular, Medium, Semibold или Bold ([typography]). → Цифры веса и повторов делаем Semibold или Bold, чтобы они читались одним взглядом.
- **Кастомный шрифт должен поддерживать Dynamic Type и Bold Text**, как системный ([typography]). → Берём SF Pro (системный) и не встраиваем его в приложение ([typography]).
- **При росте шрифта сокращать truncation и число колонок, иерархию сохранять** ([typography]).

iOS text styles, размер **Large (default)** ([typography], Specifications):

| Style | Weight | Size, pt | Leading, pt | Emphasized | В трекере |
|---|---|---|---|---|---|
| Large Title | Regular | 34 | 41 | Bold | (экранный заголовок, если будет) |
| Title 1 | Regular | 28 | 34 | Bold | цифры таймера в доке |
| Title 2 | Regular | 22 | 28 | Bold | — |
| Title 3 | Regular | 20 | 25 | Semibold | название упражнения |
| Headline | Semibold | 17 | 22 | Semibold | заголовок sheet |
| Body | Regular | 17 | 22 | Semibold | значения в строке подхода |
| Callout | Regular | 16 | 21 | Semibold | — |
| Subhead | Regular | 15 | 20 | Semibold | подписи полей |
| Footnote | Regular | 13 | 18 | Semibold | статус синхронизации |
| Caption 1 | Regular | 12 | 16 | Semibold | номер подхода, «разминка» |
| Caption 2 | Regular | 11 | 13 | Semibold | — |

Для масштаба: на xxxLarge Large Title равен 40 pt, на AX5 Body равен 53 pt и Large Title 60 pt ([typography]).

## 4. Color & Dark Mode

- **Брать системные и dynamic (semantic) colors и не хардкодить их значения**: они меняются от релиза к релизу ([color]). Фоны: `systemBackground` / `secondary…` / `tertiary…` или grouped-варианты. Текст: `label`, `secondaryLabel`, `tertiaryLabel`, `quaternaryLabel`, `placeholderText`, `separator`, `link` ([color], iOS). → Карточки делаем на `secondarySystemBackground`, экран на `systemBackground`.
- **Не переопределять смысл semantic colors**: `separator` не используют как цвет текста ([color]).
- **Один цвет означает одно** ([color]). → Accent отдаём только под интерактив и «выполнено». Красный оставляем только для destructive.
- **Не передавать информацию одним цветом**, дублировать формой или иконкой ([color], [accessibility]). → У выполненного подхода есть и ✓ (`checkmark`), и заливка. Для RPE 9–10 показываем текст или иконку, а не только красный.
- **Контраст по WCAG AA**: текст до 17 pt требует 4.5:1, от 18 pt 3:1, bold 3:1 ([accessibility]). Dark Mode требует не ниже 4.5:1, для кастомных цветов рекомендуется 7:1, особенно на мелком тексте ([dark-mode]).
- **Поддерживать Light и Dark, своего переключателя темы в приложении не делать** ([dark-mode]). → В ⚙ пункта «Тема» нет, следуем системной настройке.
- **Проверять в разном освещении**: на ярком свету цвета темнеют и приглушаются ([color]). Проверять с Increase Contrast и Reduce Transparency ([dark-mode]). → Прогнать прототип на ярком и тусклом свету зала.
- **В Dark Mode есть base и elevated фоны**: sheet автоматически получает elevated ([dark-mode]). → Для фона sheets берём системные фоны, а не свой цвет.
- Hex-значения системных цветов **[не подтверждено]**: в JSON они даны картинками. Да и не нужны: HIG велит брать значения через API.

## 5. Touch targets & Buttons

- **Hit region кнопки от 44×44 pt** ([buttons]). По платформе default 44×44 pt, минимум 28×28 pt ([accessibility]). → ✓, ±15 с, пауза, ± у степпера получают не меньше 44×44. Для потных рук и одной руки лучше 48–56 (это наше решение, а не HIG).
- **Отступы между контролами так же важны, как размер**: около 12 pt вокруг элементов с bezel, около 24 pt вокруг элементов без bezel ([accessibility]). → ✓ ставим подальше от поля RPE, «−15» подальше от «+15».
- **Один-два prominent button на экран** ([buttons]). → Prominent только «Завершить тренировку» (или «Пропустить отдых» в доке).
- **Предпочтительный вариант выделять стилем, а не размером** ([buttons]).
- **У кастомной кнопки должен быть press state** ([buttons]). → У всех наших `GestureDetector`/`InkWell` есть видимое нажатие.
- **Destructive action не получает role primary**, destructive окрашивается в system red ([buttons]).
- **Если действие не мгновенное, показать activity indicator прямо в кнопке и сменить подпись** («Checkout» → «Checking out…») ([buttons], iOS). → «Завершить» → «Сохраняю…» со спиннером.
- **Простые жесты для частых действий и экранная альтернатива любому жесту** ([accessibility]). → Удаление подхода свайпом дублируется пунктом меню или кнопкой.

## 6. Sheets / Alerts / Action sheets

- **Sheet нужен для короткой задачи с возвратом к родительскому экрану** ([sheets]). → Завершение с оценкой 1–10 и настройки делаем sheets.
- **Одновременно открыт только один sheet** ([sheets]). → Из настроек не открываем второй sheet: сначала закрываем первый.
- **Detents: medium (около половины) и large. Grabber у resizable sheet обязателен**, он работает и с VoiceOver ([sheets]). → Завершение открываем на medium, настройки на medium с возможностью растянуть до large.
- **Swipe-to-dismiss поддерживается. Если есть несохранённые изменения, спрашиваем через action sheet** ([sheets]). → Оценку выставили, но не сохранили и свайпнули: action sheet «Сохранить / Отменить изменения».
- **Кнопка Done всегда в паре с Cancel. Cancel слева (leading), Done справа (trailing)** ([sheets], iOS).
- **Alert показываем редко, для чисто информационных сообщений не используем, на старте приложения не показываем** ([alerts]). → «Нет сети» выводим в строку статуса синхронизации, alert не нужен ([alerts], [feedback]).
- **Alert нужен для редкого необратимого destructive-действия. На частые и отменяемые действия alert не ставим** ([alerts], [feedback]). → Сбросить день или удалить данные: alert. Снять ✓ или убрать подход: без подтверждения, с undo.
- **Кнопки alert**: конкретный глагол («Удалить», «Сбросить»), не «OK», «Да» или «Нет». В паре с destructive всегда «Cancel». Cancel не делаем кнопкой по умолчанию ([alerts]).
- **Выбор, связанный с намеренным действием, делается action sheet, а не alert**. Destructive вверху, Cancel внизу, без скролла ([action-sheets]).

## 7. Pickers / Steppers / Text fields / Toggles

- **Stepper не показывает значение: рядом должно стоять поле с текущим числом** ([steppers]). → «Подходов: 4 [−][+]».
- **Если значения меняются сильно, stepper дополняют text field** ([steppers]). → Вес правится полем, мелкие шаги можно делать кнопками ±.
- **Клавиатура должна соответствовать типу данных** ([text-fields], [virtual-keyboards]). В HIG перечислены **Number pad**, **Decimal pad** и **Numbers and punctuation** ([virtual-keyboards]). → Повторы: Number pad (`TextInputType.number`). Вес: Decimal pad (`TextInputType.numberWithOptions(decimal: true)`), потому что бывает 22.5.
- **Для чисел использовать number formatter, учитывать локаль** (десятичный разделитель) ([text-fields]). → Принимаем и «,», и «.».
- **Валидировать поле, когда это уместно** ([text-fields]). → RPE вне 6–10 и нечисловой ввод подсвечиваем сразу.
- **Placeholder исчезает при вводе, поэтому нужна отдельная подпись поля** ([text-fields]). → Над колонками стоят подписи «Повт / Кг / RPE», в поле placeholder с плановым значением.
- **Держать важный UI видимым над клавиатурой через keyboard layout guide** ([virtual-keyboards], iOS). → При фокусе поля скроллим карточку над клавиатурой, док таймера клавиатуру не перекрывает.
- **Picker показывают в контексте, рядом с редактируемым полем, без перехода на другой экран** ([pickers]). → RPE 6–10 даёт всего 5 значений. HIG для коротких списков советует pull-down button, а не picker, так что это menu или короткий ряд кнопок.
- **Switch ставят только в строку списка. Вне списка делают кнопку-toggle** ([toggles], iOS). Состояние не должно передаваться одним цветом ([toggles]). → ✓ подхода делаем кнопкой-toggle (контур → заливка с галочкой). Switch остаётся только в настройках.

## 8. Feedback & Haptics

- **Статус встраивать в интерфейс рядом с объектом, а не прерывать** ([feedback]). → Строка «Синхронизировано / Ожидает / Ошибка» с иконкой.
- **Дублировать feedback каналами**: цвет, текст, звук, haptics. Тогда его поймут и с выключенным звуком, и не глядя на экран ([feedback], [accessibility]). → Конец отдыха: haptic, звук и визуальное состояние дока.
- **Подтверждать только значимое завершение** ([feedback]). → «Тренировка сохранена» подтверждаем, каждый ✓ отдельным тостом не подтверждаем.
- **В iOS три категории feedback generator**: notification (исход задачи), impact (физическая метафора), selection (значение меняется) ([playing-haptics], iOS). → ✓ подхода: impact. Смена RPE или шага степпера: selection. Сохранение тренировки или конец отдыха: notification.
- **Паттерны по документированному смыслу, согласованно, без злоупотребления, короткие для дискретных событий** ([playing-haptics]).
- **Haptics делаем отключаемыми** ([playing-haptics]). → Тумблер в ⚙.
- **Анимацию можно прервать, частые взаимодействия не анимировать** ([motion]). → Нажатие ✓ без долгой анимации.
- Точные имена подтипов notification-haptic (success / warning / error) и impact (light / medium / heavy …) **[не подтверждено]** в тексте HIG: на странице только категории. Подтипы смотреть в документации `UIFeedbackGenerator`.

## 9. Notifications (таймер отдыха)

- **Нужно согласие пользователя. Разрешение спрашиваем в момент, когда оно понятно зачем** ([notifications], [managing-notifications]). → Запрос при первом старте таймера, а не при запуске приложения.
- **Interruption levels**: Passive, Active (default), Time Sensitive, Critical. **Time Sensitive обходит scheduled delivery и Focus, но не Ring/Silent switch**. Critical требует entitlement и предназначен для здоровья и безопасности ([managing-notifications]). → «Отдых закончился» получает **Time Sensitive**, Critical не используем.
- **Time Sensitive только для событий «сейчас или в пределах часа»** ([managing-notifications]). Отдых укладывается.
- **Не слать несколько уведомлений об одном и том же** ([notifications]). → Одно уведомление на окончание отдыха. «Переотдых» уведомлениями не спамим, показываем в UI.
- **Пока приложение на экране, уведомление не появляется, информацию подаём ненавязчиво в UI** ([notifications]). → На переднем плане срабатывают haptic и док.
- **Коротко, без имени приложения, без приватных данных. Нужен текст на случай скрытых previews** ([notifications]). → «Отдых окончен · Жим ногами, подход 3».
- **Actions (до 4 кнопок) только полезные, не «открыть приложение»** ([notifications]). → Можно «+15 с».
- **Live Activity** подходит для задач с началом и концом (до 8 ч), показывается на Lock Screen и в Dynamic Island. Текст крупный, weight не меньше medium, без чувствительных данных ([live-activities]). → Кандидат для таймера отдыха на заблокированном экране.
- **Badge только для числа непрочитанных уведомлений** ([notifications]). → Badge не используем.

## 10. Loading & Progress

- **Показывать что-то сразу**: placeholder или кэш вместо пустого экрана ([loading]). Проблему на старте показывать некрасным label с кэшированными данными ([alerts]). → Сначала день из локального кэша, синхронизация в фоне.
- **Давать работать, пока идёт загрузка** ([loading]). → Отмечать подходы можно офлайн.
- **Determinate индикатор лучше indeterminate. Indeterminate подходит для синхронизации, когда длительность неизвестна** ([progress-indicators]). → Синхронизация идёт маленьким spinner в строке статуса. Прогресс дня (N из M подходов) делаем determinate.
- **Индикатор всегда в одном месте, стоящий индикатор выглядит как зависание. При сбое объяснить, что делать** ([progress-indicators]). → «Не отправлено · Повторить».
- **Не заменять спиннер на progress bar и обратно** ([progress-indicators]).
- **Автообновление плюс опциональный pull-to-refresh** ([progress-indicators], iOS).
- **Без расплывчатых подписей вроде «Loading»** ([progress-indicators]).

## 11. Accessibility

- **VoiceOver: labels на всех ключевых и кастомных элементах, декоративное скрывать** ([voiceover]). → ✓ читается как «Подход 2, 8 повторов, 100 кг, выполнен», кнопки таймера как «Добавить 15 секунд».
- **Группировать и упорядочивать элементы для VoiceOver, сообщать об изменениях layout** ([voiceover]). → Строку подхода отдаём одним элементом (`MergeSemantics`) с actions. Про старт и конец отдыха делаем announcement.
- **Заголовки и headings для навигации** ([voiceover]). → Названия упражнений помечаем как header.
- **Reduce Motion**: уменьшить автоматические и повторяющиеся анимации, zoom и scale, переходы заменять fade ([accessibility]). → При `MediaQuery.disableAnimations` таймер не пульсирует, переходы идут через fade.
- **Bold Text**: системный шрифт поддерживает его сам, кастомный должен реализовать ([typography]). → Учитываем `MediaQuery.boldText`. Отдельных правил сверх этого в HIG **[не подтверждено]**.
- **Не завязывать UI на таймер с авто-dismiss, закрывать явным действием** ([accessibility]). → Тосты не должны быть единственным каналом, sheet завершения сам не закрывается.
- **Minimum control size и spacing** даны в разделе 5 ([accessibility]).
- **Voice Control, Switch Control, Full Keyboard Access** требуют корректных labels ([accessibility]).

## 12. SF Symbols

- **SF Symbols подстраиваются под weight и size текста, Dynamic Type и Dark Mode** ([sf-symbols], [typography], [dark-mode]). → Во Flutter берём `CupertinoIcons` или шрифт SF Symbols. Иконки растут вместе с текстом ([typography]).
- **9 weights, 3 scales (small, medium, large). Weight символа совпадает с соседним текстом** ([sf-symbols]).
- **Варианты**: outline для toolbar и списков, **fill для tab bar, selection и accent**, slash для «недоступно» ([sf-symbols]). → `checkmark.circle` → `checkmark.circle.fill` при выполнении. `timer`, `pause.fill`, `arrow.clockwise`.
- **Rendering modes**: monochrome, hierarchical, palette, multicolor. Проверять читаемость в каждом контексте ([sf-symbols]).
- **Анимации (bounce, pulse, replace …) скупо и по делу** ([sf-symbols]). → Replace для play/pause, bounce на ✓ (с оглядкой на Reduce Motion).
- **SF Symbols нельзя использовать в app icon и логотипах** ([sf-symbols]). App icon: простая форма без текста, варианты default, dark, clear и tinted ([app-icons]).

---

## Чек-лист для прототипа

1. [ ] Все интерактивные элементы (✓, ±15 с, пауза, ± степпера, поля) имеют hit area ≥ 44×44 pt ([buttons]).
2. [ ] Между соседними кнопками ≥ 12 pt для элементов с bezel и ≥ 24 pt без bezel ([accessibility]).
3. [ ] Док таймера и нижний контент внутри safe area, последняя карточка не прячется под доком.
4. [ ] Дни переключаются segmented control (≤ 5 сегментов, одинаковой ширины, только текст) ([segmented-controls]).
5. [ ] Неделя выбирается pull-down/menu, а не отдельным экраном ([pickers]).
6. [ ] Весь текст идёт через text styles. Экран работает на AX5 без обрезания цифр, строка подхода переносится ([typography]).
7. [ ] Нет весов Ultralight, Thin, Light. Минимальный текст ≥ 11 pt ([typography], [accessibility]).
8. [ ] Только semantic/system colors, без хардкода. Light и Dark выглядят корректно, своего переключателя темы нет ([color], [dark-mode]).
9. [ ] Контраст текста ≥ 4.5:1 (≤ 17 pt) в обеих темах. Проверено с Increase Contrast ([accessibility]).
10. [ ] Состояние ✓ и высокий RPE различимы без цвета (форма или иконка) ([color], [toggles]).
11. [ ] Один prominent button на экране. Destructive красный и не primary ([buttons]).
12. [ ] У каждой кастомной кнопки есть press state ([buttons]).
13. [ ] Повторы вводятся с Number pad, вес с Decimal pad, принимаются «,» и «.» ([virtual-keyboards], [text-fields]).
14. [ ] Рядом со степпером видно текущее значение ([steppers]).
15. [ ] Sheets завершения и настроек открываются по одному, с grabber, medium detent и swipe-to-dismiss. При несохранённом вводе появляется action sheet ([sheets]).
16. [ ] Alert только на редкое необратимое destructive. Кнопки названы глаголами, есть «Отмена», которая не стоит по умолчанию ([alerts]).
17. [ ] Частые отменяемые действия (снять ✓, удалить подход) идут без alert, с undo ([alerts], [feedback]).
18. [ ] Офлайн и ошибки синхронизации показаны в строке статуса, а не alert. Кэш отображается сразу ([alerts], [loading]).
19. [ ] Spinner синхронизации в одном месте. Прогресс дня determinate ([progress-indicators]).
20. [ ] Haptics: impact на ✓, selection на смену значения, notification на конец отдыха и сохранение. Отключаются в ⚙ ([playing-haptics]).
21. [ ] Уведомление «Отдых окончен»: Time Sensitive, одно на событие, короткое. Разрешение запрашивается при первом таймере ([managing-notifications], [notifications]).
22. [ ] Таймер корректно работает при заблокированном телефоне (уведомление или Live Activity) ([live-activities]).
23. [ ] VoiceOver: у строки подхода и кнопок таймера осмысленные labels, названия упражнений размечены как headers, о старте и конце отдыха есть announcement ([voiceover]).
24. [ ] Reduce Motion убирает пульсации и scale-анимации. Bold Text учитывается ([accessibility], [typography]).
25. [ ] У каждого жеста (свайп удаления) есть экранная альтернатива ([accessibility]).

[layout]: https://developer.apple.com/design/human-interface-guidelines/layout
[tab-bars]: https://developer.apple.com/design/human-interface-guidelines/tab-bars
[segmented-controls]: https://developer.apple.com/design/human-interface-guidelines/segmented-controls
[typography]: https://developer.apple.com/design/human-interface-guidelines/typography
[color]: https://developer.apple.com/design/human-interface-guidelines/color
[dark-mode]: https://developer.apple.com/design/human-interface-guidelines/dark-mode
[buttons]: https://developer.apple.com/design/human-interface-guidelines/buttons
[sheets]: https://developer.apple.com/design/human-interface-guidelines/sheets
[alerts]: https://developer.apple.com/design/human-interface-guidelines/alerts
[action-sheets]: https://developer.apple.com/design/human-interface-guidelines/action-sheets
[pickers]: https://developer.apple.com/design/human-interface-guidelines/pickers
[steppers]: https://developer.apple.com/design/human-interface-guidelines/steppers
[text-fields]: https://developer.apple.com/design/human-interface-guidelines/text-fields
[virtual-keyboards]: https://developer.apple.com/design/human-interface-guidelines/virtual-keyboards
[toggles]: https://developer.apple.com/design/human-interface-guidelines/toggles
[playing-haptics]: https://developer.apple.com/design/human-interface-guidelines/playing-haptics
[feedback]: https://developer.apple.com/design/human-interface-guidelines/feedback
[notifications]: https://developer.apple.com/design/human-interface-guidelines/notifications
[managing-notifications]: https://developer.apple.com/design/human-interface-guidelines/managing-notifications
[live-activities]: https://developer.apple.com/design/human-interface-guidelines/live-activities
[loading]: https://developer.apple.com/design/human-interface-guidelines/loading
[progress-indicators]: https://developer.apple.com/design/human-interface-guidelines/progress-indicators
[accessibility]: https://developer.apple.com/design/human-interface-guidelines/accessibility
[voiceover]: https://developer.apple.com/design/human-interface-guidelines/voiceover
[motion]: https://developer.apple.com/design/human-interface-guidelines/motion
[sf-symbols]: https://developer.apple.com/design/human-interface-guidelines/sf-symbols
[app-icons]: https://developer.apple.com/design/human-interface-guidelines/app-icons
