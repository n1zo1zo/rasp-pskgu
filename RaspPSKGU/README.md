# Расписание ПсковГУ

Неофициальный iPhone-клиент расписания колледжа ПсковГУ с виджетом на рабочий экран.
Дизайн — Liquid Glass (iOS 26), тёмная тема с оранжевым акцентом.

- Группы по умолчанию: `102s` (1-02С), `101sisa` (1-01СиСА), `101mtrpo` (1-01МТРПО)
- Источник: https://rasp.pskgu.ru/k/groups/102s.html
- Данные парсятся из HTML сайта, кэшируются и обновляются в фоне.
- Группы можно листать свайпом или переключать чипами; список меняется в настройках.
- Виджеты: small / medium / large + экран блокировки.

## Требования

- iPhone 14 Pro с iOS 26 (проект собран под `IPHONEOS_DEPLOYMENT_TARGET = 26.0`)
- Mac с **Xcode 26** — либо сборка в GitHub Actions (см. ниже)
- Аккаунт Apple ID для установки (бесплатного достаточно, подпись живёт 7 дней)

> iOS-приложение нельзя собрать на Windows: нужен Xcode. Ниже — два пути.

## Путь 1. Сборка в GitHub Actions (без своего Mac)

1. Запушь в репозиторий на GitHub папку `RaspPSKGU/` **и** файл `.github/workflows/ios.yml` из корня рабочей папки.
2. Открой **Actions → iOS build → Run workflow**.
3. Дождись артефакта `RaspPSKGU-ipa` — внутри `RaspPSKGU-unsigned.ipa`.
4. Подпиши и установи `.ipa` через [Sideloadly](https://sideloadly.io) или AltStore:
   - подключи iPhone, перетащи `.ipa` в Sideloadly, введи Apple ID;
   - приложение появится на телефоне;
   - бесплатная подпись истекает через 7 дней — просто повтори установку.
5. Виджет: долгое нажатие на рабочем экране → «Добавить виджет» → «Расписание».

Файл воркфлоу: `.github/workflows/ios.yml` в корне репозитория.

## Путь 2. Сборка на Mac

```bash
open RaspPSKGU/RaspPSKGU.xcodeproj
```

1. Выбери target `RaspPSKGU` → Signing & Capabilities → своя команда (Personal Team).
2. Bundle Identifier можно оставить `ru.pskgu.rasp` (или заменить на свой).
3. Подключи iPhone, выбери его как устройство и нажми Run.
4. На телефоне: Настройки → Основные → VPN и управление устройством → доверять профилю.

Для архива: Product → Archive → Distribute App → Development/Ad Hoc.

## Структура

```
RaspPSKGU/
├── RaspPSKGU.xcodeproj        # приложение + виджет
├── Shared/                    # общий код обоих таргетов
│   ├── Models.swift           # Lesson, ScheduleDay, Schedule, календарь
│   ├── ScheduleParser.swift   # парсер HTML расписания
│   ├── ScheduleLoader.swift   # сеть, кэш, офлайн-снимок
│   ├── Theme.swift            # палитра
│   └── ScheduleSnapshots.json # вшитые расписания трёх групп
├── Rasp/                      # UI приложения
│   ├── RaspApp.swift          # точка входа, стеклянный таб-бар
│   ├── ScheduleScreen.swift   # группы, свайп, неделя, дни
│   ├── LessonViews.swift      # карточка и детали пары
│   ├── SettingsScreen.swift   # список групп, статус данных
│   ├── ScheduleStore.swift    # состояние и обновление
│   ├── Glass.swift            # фон, стеклянные карточки
│   └── Assets.xcassets
├── Widget/                    # WidgetKit
│   ├── RaspWidget.swift       # bundle, провайдер, таймлайн
│   └── WidgetViews.swift      # small/medium/large/lock screen
├── tools/make-snapshot.ps1    # снимок одной группы
└── tools/make-snapshots.ps1   # общий ScheduleSnapshots.json
```

## Как это работает

- **Парсинг.** Страница расписания — статический HTML: недели → строки дней
  (`data-schedule-date-iso`) → ячейки (`data-pair-index`, `data-start`, `data-end`)
  → блоки `lesscount1/lesscount2` с предметом, типом, преподавателем и аудиторией.
- **Кэш.** Разобранные расписания лежат в `Caches/schedule-cache-<код>.json`,
  свежесть — 3 часа в приложении и 1 час в виджете.
- **Офлайн.** Если сети нет, показывается кэш, затем вшитый `ScheduleSnapshots.json`.
- **Виджет.** Сам ходит в сеть в `TimelineProvider` и пересчитывает таймлайн
  на стартах/концах пар, поэтому статус «сейчас идёт» не отстаёт.
  App Group не используется — так подпись работает и на бесплатном Apple ID.
  Из-за этого виджет всегда смотрит группу `102s`; код задаётся
  в `ScheduleLoader.defaultCode`.

## Смена группы

- Свайп влево/вправо по расписанию или чипы групп под заголовком.
- «Настройки» → «Группы»: добавить код (`101sisa`, `101-сиса` и т.п.),
  выбрать активную или удалить. Последнюю группу удалить нельзя.
- Для виджета поменяй `defaultCode` в `Shared/ScheduleLoader.swift` и пересобери.

## Обновление вшитого расписания

Сохрани страницы групп в папку `pages/` (имена `102s.html`, `101sisa.html`,
`101mtrpo.html`), затем:

```powershell
powershell -ExecutionPolicy Bypass -File tools/make-snapshots.ps1 -PagesDir pages
```

Скрипт соберёт `Shared/ScheduleSnapshots.json` со всеми группами.
Для одной группы:

```powershell
powershell -ExecutionPolicy Bypass -File tools/make-snapshot.ps1 `
  -Html pages\102s.html -Out Shared\102s.json -Code 102s
```

HTML можно взять из кэша браузера или сохранить страницу группы
(кодировка UTF-8, иначе названия превратятся в кракозябры).

## Ограничения

- Сайт не отдаёт API — только HTML, вёрстка может измениться в любой момент.
- Замены/отмены пар сайт не помечает, приложение их тоже не показывает.
- Время пар — псковское (Europe/Moscow), оно же используется для «сейчас идёт».
